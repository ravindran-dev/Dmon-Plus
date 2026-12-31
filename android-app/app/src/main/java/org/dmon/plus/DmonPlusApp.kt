// SPDX-License-Identifier: MIT
package org.dmon.plus

import android.app.Application
import org.dmon.plus.net.DmonEngine

class DmonPlusApp : Application() {
    lateinit var engine: DmonEngine
        private set

    override fun onCreate() {
        super.onCreate()
        engine = DmonEngine(this)
    }
}
