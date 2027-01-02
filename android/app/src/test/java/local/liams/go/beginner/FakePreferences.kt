package local.liams.go.beginner

import android.content.SharedPreferences

/** In-memory [SharedPreferences] for local unit tests. */
internal class FakePreferences : SharedPreferences, SharedPreferences.Editor {
    private val values = mutableMapOf<String, Any?>()

    @Suppress("UNCHECKED_CAST")
    private fun <T> read(key: String, fallback: T): T = if (key in values) values[key] as T else fallback
    private fun write(key: String, value: Any?) = apply { values[key] = value }

    override fun getAll() = values
    override fun getString(key: String, fallback: String?) = read(key, fallback)
    override fun getStringSet(key: String, fallback: MutableSet<String>?) = read(key, fallback)
    override fun getInt(key: String, fallback: Int) = read(key, fallback)
    override fun getLong(key: String, fallback: Long) = read(key, fallback)
    override fun getFloat(key: String, fallback: Float) = read(key, fallback)
    override fun getBoolean(key: String, fallback: Boolean) = read(key, fallback)
    override fun contains(key: String) = key in values
    override fun edit() = this
    override fun putString(key: String, value: String?) = write(key, value)
    override fun putStringSet(key: String, value: MutableSet<String>?) = write(key, value)
    override fun putInt(key: String, value: Int) = write(key, value)
    override fun putLong(key: String, value: Long) = write(key, value)
    override fun putFloat(key: String, value: Float) = write(key, value)
    override fun putBoolean(key: String, value: Boolean) = write(key, value)
    override fun remove(key: String) = apply { values.remove(key) }
    override fun clear() = apply { values.clear() }
    override fun commit() = true
    override fun apply() = Unit
    override fun registerOnSharedPreferenceChangeListener(l: SharedPreferences.OnSharedPreferenceChangeListener) = Unit
    override fun unregisterOnSharedPreferenceChangeListener(l: SharedPreferences.OnSharedPreferenceChangeListener) = Unit
}
