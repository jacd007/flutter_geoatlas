package com.geoatlas.flutter_geoatlas

/**
 * Arguments received from Dart, validated and clamped so malformed input
 * can never reach LocationManager.
 */
data class GpsRequestOptions(
    val accuracy: String,
    val timeoutMs: Long,
    val distanceFilterMeters: Float,
    val intervalMs: Long,
) {
    /** Whether the GPS receiver should be preferred over network location. */
    val wantsPrecise: Boolean
        get() = accuracy == "high" || accuracy == "best"

    companion object {
        private val ACCURACIES = setOf("lowest", "low", "medium", "high", "best")

        fun from(arguments: Any?): GpsRequestOptions {
            val map = arguments as? Map<*, *> ?: emptyMap<Any, Any>()
            val accuracy = (map["accuracy"] as? String)?.takeIf { it in ACCURACIES } ?: "high"
            return GpsRequestOptions(
                accuracy = accuracy,
                timeoutMs = number(map["timeoutMs"], 20_000.0).toLong().coerceIn(1_000L, 600_000L),
                distanceFilterMeters =
                    number(map["distanceFilterMeters"], 0.0).toFloat().coerceIn(0f, 100_000f),
                intervalMs = number(map["intervalMs"], 1_000.0).toLong().coerceIn(0L, 3_600_000L),
            )
        }

        private fun number(value: Any?, fallback: Double): Double {
            val number = (value as? Number)?.toDouble() ?: return fallback
            return if (number.isFinite()) number else fallback
        }
    }
}
