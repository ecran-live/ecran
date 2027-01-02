package live.ecran.app

import android.content.Context
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import java.net.Inet4Address
import java.net.InetAddress

/**
 * The servers of the home's network, as Android's own finder says them.
 *
 * While somebody listens, the network is looked through for the service
 * `_ecran._tcp`. Each time the list changes, the whole of it is sent:
 * each server a name, and once the finder said them, an address in
 * numbers and a port. Nothing here is judged: a name and an address are
 * what anybody on the network may say, and Dart holds each before a
 * page sees it.
 */
class Finding(context: Context) : EventChannel.StreamHandler {
    private val nsd = context.getSystemService(Context.NSD_SERVICE) as? NsdManager
    private val main = Handler(Looper.getMainLooper())
    private var look: Look? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        stop()
        val nsd = nsd ?: return
        look = Look(nsd, events).also { it.begin() }
    }

    override fun onCancel(arguments: Any?) = stop()

    /** The network is looked through no longer, and nothing more is said. */
    fun stop() {
        look?.end()
        look = null
    }

    /**
     * One look through the network, from a listener that came to one
     * that went. The finder answers on a thread of its own: everything
     * it says is carried to the main thread, which alone touches what is
     * held here, and is dropped once the look has ended.
     */
    private inner class Look(
        private val nsd: NsdManager,
        private val events: EventChannel.EventSink,
    ) : NsdManager.DiscoveryListener {
        private var ended = false

        /** What is said of each server, by its name, in the order found. */
        private val found = LinkedHashMap<String, Map<String, Any?>>()

        /** Those whose address is still to be asked for, one at a time. */
        private val waiting = ArrayDeque<NsdServiceInfo>()
        private var asking = false

        fun begin() {
            try {
                nsd.discoverServices(SERVICE, NsdManager.PROTOCOL_DNS_SD, this)
            } catch (_: RuntimeException) {
                ended = true
            }
        }

        fun end() {
            if (ended) return
            ended = true
            try {
                nsd.stopServiceDiscovery(this)
            } catch (_: RuntimeException) {
                // A look that never began has nothing to stop.
            }
        }

        override fun onServiceFound(info: NsdServiceInfo) = onMain {
            val name = info.serviceName ?: return@onMain
            if (name !in found) {
                if (found.size >= MOST) return@onMain
                found[name] = said(name, null, null)
                say()
            }
            if (waiting.none { it.serviceName == name }) waiting.addLast(info)
            askNext()
        }

        override fun onServiceLost(info: NsdServiceInfo) = onMain {
            val name = info.serviceName ?: return@onMain
            waiting.removeAll { it.serviceName == name }
            if (found.remove(name) != null) say()
        }

        /** A network that cannot be looked through: the page has its typed address. */
        override fun onStartDiscoveryFailed(serviceType: String, errorCode: Int) = onMain { ended = true }

        override fun onStopDiscoveryFailed(serviceType: String, errorCode: Int) {}

        override fun onDiscoveryStarted(serviceType: String) {}

        override fun onDiscoveryStopped(serviceType: String) {}

        /**
         * Asks the finder where the next server is. One is asked at a
         * time, on every Android: before Android 14 the finder refuses a
         * second ask while one stands, and one way for all of them is
         * one way that is run.
         */
        @Suppress("DEPRECATION")
        private fun askNext() {
            if (asking || ended) return
            val info = waiting.removeFirstOrNull() ?: return
            val name = info.serviceName
            asking = true
            val answer = object : NsdManager.ResolveListener {
                override fun onResolveFailed(failed: NsdServiceInfo, errorCode: Int) = onMain {
                    asking = false
                    askNext()
                }

                override fun onServiceResolved(resolved: NsdServiceInfo) = onMain {
                    asking = false
                    // A server that went while it was asked after is not said again.
                    if (name in found) {
                        found[name] = said(name, numbers(resolved), resolved.port)
                        say()
                    }
                    askNext()
                }
            }
            try {
                nsd.resolveService(info, answer)
            } catch (_: RuntimeException) {
                asking = false
            }
        }

        private fun say() = events.success(found.values.toList())

        private fun onMain(what: () -> Unit) {
            main.post { if (!ended) what() }
        }
    }

    private companion object {
        /** How a server says on a network that it is there. */
        const val SERVICE = "_ecran._tcp"

        /** As many as Dart takes of a list. */
        const val MOST = 32

        fun said(name: String, host: String?, port: Int?): Map<String, Any?> =
            mapOf("name" to name, "host" to host, "port" to port)

        /**
         * A server's address in numbers, one of the older kind before one
         * of the newer: the address a home's network most often has. No
         * name is handed on, since a name would be looked up.
         */
        @Suppress("DEPRECATION")
        fun numbers(resolved: NsdServiceInfo): String? {
            val all: List<InetAddress> =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                    resolved.hostAddresses
                } else {
                    listOfNotNull(resolved.host)
                }
            return (all.firstOrNull { it is Inet4Address } ?: all.firstOrNull())?.hostAddress
        }
    }
}
