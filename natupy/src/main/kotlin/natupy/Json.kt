package natupy

/** Minimal JSON reader for the bundled ASCII coefficient files, so the library needs no dependency. */
internal class Json private constructor(private val s: String) {
    private var i = 0

    companion object {
        /** Objects become Map, arrays List (or DoubleArray when they start with a number), numbers Double. */
        fun parse(text: String): Any? {
            val p = Json(text)
            val value = p.value()
            p.space()
            require(p.i == text.length) { "trailing text in JSON" }
            return value
        }
    }

    private fun space() {
        while (i < s.length && s[i].isWhitespace()) i++
    }

    private fun take(c: Char) {
        space()
        require(i < s.length && s[i] == c) { "expected '$c' at $i" }
        i++
    }

    private fun peek(): Char {
        space()
        require(i < s.length) { "unexpected end of JSON" }
        return s[i]
    }

    private fun value(): Any? = when (peek()) {
        '{' -> obj()
        '[' -> array()
        '"' -> string()
        't' -> word("true", true)
        'f' -> word("false", false)
        'n' -> word("null", null)
        else -> number()
    }

    private fun word(w: String, v: Any?): Any? {
        require(s.startsWith(w, i)) { "bad literal at $i" }
        i += w.length
        return v
    }

    private fun string(): String {
        take('"')
        val end = s.indexOf('"', i)
        require(end >= 0) { "unterminated string" }
        val text = s.substring(i, end)
        require('\\' !in text) { "escapes are not supported" }
        i = end + 1
        return text
    }

    private fun number(): Double {
        val start = i
        while (i < s.length && (s[i] in '0'..'9' || s[i] in "+-.eE")) i++
        return s.substring(start, i).toDouble()
    }

    private fun obj(): Map<String, Any?> {
        val out = LinkedHashMap<String, Any?>()
        take('{')
        if (peek() == '}') { i++; return out }
        while (true) {
            space()
            val key = string()
            take(':')
            out[key] = value()
            if (peek() == ',') i++ else { take('}'); return out }
        }
    }

    private fun array(): Any {
        take('[')
        if (peek() == ']') { i++; return emptyList<Any?>() }
        if (peek() == '-' || peek() in '0'..'9') {
            var out = DoubleArray(16)
            var n = 0
            while (true) {
                space()
                if (n == out.size) out = out.copyOf(2 * n)
                out[n++] = number()
                if (peek() == ',') i++ else { take(']'); return out.copyOf(n) }
            }
        }
        val out = ArrayList<Any?>()
        while (true) {
            out.add(value())
            if (peek() == ',') i++ else { take(']'); return out }
        }
    }
}
