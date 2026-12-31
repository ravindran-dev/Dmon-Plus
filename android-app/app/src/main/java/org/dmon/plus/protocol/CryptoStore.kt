// SPDX-License-Identifier: MIT
package org.dmon.plus.protocol

import android.content.Context
import android.util.Base64
import org.bouncycastle.asn1.x500.X500Name
import org.bouncycastle.cert.jcajce.JcaX509CertificateConverter
import org.bouncycastle.cert.jcajce.JcaX509v3CertificateBuilder
import org.bouncycastle.jce.provider.BouncyCastleProvider
import org.bouncycastle.operator.jcajce.JcaContentSignerBuilder
import java.math.BigInteger
import java.security.KeyFactory
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.MessageDigest
import java.security.PrivateKey
import java.security.SecureRandom
import java.security.Security
import java.security.cert.CertificateFactory
import java.security.cert.X509Certificate
import java.security.spec.ECGenParameterSpec
import java.security.spec.PKCS8EncodedKeySpec
import java.util.Date
import java.util.UUID
import javax.net.ssl.KeyManagerFactory
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLSocket
import javax.net.ssl.TrustManager
import javax.net.ssl.X509TrustManager

class CryptoStore(context: Context) {
    private val prefs = context.getSharedPreferences("dmon_plus_identity", Context.MODE_PRIVATE)

    val deviceId: String
    val privateKey: PrivateKey
    val certificate: X509Certificate

    init {
        if (Security.getProvider(BouncyCastleProvider.PROVIDER_NAME) == null) {
            Security.addProvider(BouncyCastleProvider())
        }
        val storedId = prefs.getString(KEY_DEVICE_ID, null)
        val id = if (!storedId.isNullOrBlank()) storedId else UUID.randomUUID().toString().replace("-", "")
        deviceId = id

        val storedKey = prefs.getString(KEY_PRIVATE_KEY, null)
        val storedCert = prefs.getString(KEY_CERTIFICATE, null)
        if (!storedKey.isNullOrBlank() && !storedCert.isNullOrBlank()) {
            val kf = KeyFactory.getInstance("EC")
            privateKey = kf.generatePrivate(PKCS8EncodedKeySpec(Base64.decode(storedKey, Base64.NO_WRAP)))
            val cf = CertificateFactory.getInstance("X.509")
            certificate = cf.generateCertificate(Base64.decode(storedCert, Base64.NO_WRAP).inputStream()) as X509Certificate
        } else {
            val kpg = KeyPairGenerator.getInstance("EC")
            kpg.initialize(ECGenParameterSpec("secp256r1"), SecureRandom())
            val pair = kpg.generateKeyPair()
            val now = System.currentTimeMillis()
            val notBefore = Date(now - 86_400_000L)
            val notAfter = Date(now + 10L * 365L * 86_400_000L)
            val subject = X500Name("CN=$id,O=Dmon,OU=Dmon Plus")
            val serial = BigInteger(128, SecureRandom()).abs()
            val builder = JcaX509v3CertificateBuilder(subject, serial, notBefore, notAfter, subject, pair.public)
            val signer = JcaContentSignerBuilder("SHA256withECDSA").build(pair.private)
            val cert = JcaX509CertificateConverter().getCertificate(builder.build(signer))

            privateKey = pair.private
            certificate = cert
            prefs.edit()
                .putString(KEY_DEVICE_ID, id)
                .putString(KEY_PRIVATE_KEY, Base64.encodeToString(pair.private.encoded, Base64.NO_WRAP))
                .putString(KEY_CERTIFICATE, Base64.encodeToString(cert.encoded, Base64.NO_WRAP))
                .apply()
        }
    }

    fun createSslContext(expectedPeerCert: X509Certificate?): SSLContext {
        val ks = KeyStore.getInstance(KeyStore.getDefaultType()).apply { load(null, null) }
        ks.setKeyEntry("dmon", privateKey, CharArray(0), arrayOf(certificate))
        val kmf = KeyManagerFactory.getInstance(KeyManagerFactory.getDefaultAlgorithm())
        kmf.init(ks, CharArray(0))

        val trustManager = object : X509TrustManager {
            override fun checkClientTrusted(chain: Array<out X509Certificate>?, authType: String?) {
                verifyPeer(chain)
            }

            override fun checkServerTrusted(chain: Array<out X509Certificate>?, authType: String?) {
                verifyPeer(chain)
            }

            private fun verifyPeer(chain: Array<out X509Certificate>?) {
                if (expectedPeerCert == null) return
                val leaf = chain?.firstOrNull() ?: throw SecurityException("Missing peer certificate")
                if (!leaf.encoded.contentEquals(expectedPeerCert.encoded)) {
                    throw SecurityException("Peer certificate mismatch")
                }
            }

            override fun getAcceptedIssuers(): Array<X509Certificate> =
                if (expectedPeerCert != null) arrayOf(expectedPeerCert) else emptyArray()
        }

        return SSLContext.getInstance("TLSv1.2").apply {
            init(kmf.keyManagers, arrayOf<TrustManager>(trustManager), SecureRandom())
        }
    }

    fun verificationKey(peerCert: X509Certificate, pairingTimestamp: Long? = null): String {
        val a = certificate.publicKey.encoded
        val b = peerCert.publicKey.encoded
        val cmp = compareUnsignedBytes(a, b)
        val first = if (cmp >= 0) a else b
        val second = if (cmp >= 0) b else a
        val digest = MessageDigest.getInstance("SHA-256")
        digest.update(first)
        digest.update(second)
        if (pairingTimestamp != null && pairingTimestamp > 0L) {
            digest.update(pairingTimestamp.toString().toByteArray(Charsets.UTF_8))
        }
        return digest.digest().joinToString("") { "%02X".format(it) }.take(8)
    }

    fun configurePeerAuth(socket: SSLSocket, isServer: Boolean, paired: Boolean) {
        socket.useClientMode = !isServer
        if (isServer) {
            if (paired) {
                socket.needClientAuth = true
            } else {
                socket.wantClientAuth = true
            }
        }
    }

    private fun compareUnsignedBytes(a: ByteArray, b: ByteArray): Int {
        val min = minOf(a.size, b.size)
        for (i in 0 until min) {
            val d = (a[i].toInt() and 0xFF) - (b[i].toInt() and 0xFF)
            if (d != 0) return d
        }
        return a.size - b.size
    }

    companion object {
        private const val KEY_DEVICE_ID = "device_id"
        private const val KEY_PRIVATE_KEY = "private_key"
        private const val KEY_CERTIFICATE = "certificate"

        fun decodeCertificate(base64: String): X509Certificate? = runCatching {
            val cf = CertificateFactory.getInstance("X.509")
            cf.generateCertificate(Base64.decode(base64, Base64.NO_WRAP).inputStream()) as X509Certificate
        }.getOrNull()

        fun encodeCertificate(cert: X509Certificate): String =
            Base64.encodeToString(cert.encoded, Base64.NO_WRAP)
    }
}
