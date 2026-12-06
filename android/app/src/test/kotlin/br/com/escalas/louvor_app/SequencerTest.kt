package br.com.escalas.louvor_app

import org.junit.Assert.assertEquals
import org.junit.Test

class SequencerTest {
    @Test fun beatsAreSampleAccurateAndDoNotDrift() {
        val sr = 48000
        val seq = Sequencer(sr).apply { bpm = 137; beats = 4 } // 137 bpm: intervalo fracionário
        val buf = ShortArray(1)
        val onsets = mutableListOf<Int>()
        val order = mutableListOf<Int>()
        for (i in 0 until sr * 60) seq.render(buf) { beat, _ -> onsets += i; order += beat }
        assertEquals(137, onsets.size)
        onsets.forEachIndexed { n, at ->
            val ideal = n * sr * 60.0 / 137
            assert(at - ideal in 0.0..1.0) { "tempo $n em $at, ideal $ideal" }
        }
        assertEquals(listOf(0, 1, 2, 3, 0, 1), order.take(6))
    }

    @Test fun subdivisionsClickBetweenBeats() {
        val sr = 48000
        val seq = Sequencer(sr).apply { bpm = 120; beats = 3; subdivision = 2 }
        val buf = ShortArray(sr * 3) // 6 tempos = 2 compassos
        val order = mutableListOf<Int>()
        seq.render(buf) { beat, _ -> order += beat }
        assertEquals(listOf(0, 1, 2, 0, 1, 2), order)
        // click de subdivisão começa 250 ms após o tempo; antes disso o click anterior já acabou
        assert(buf[sr / 4 - 1].toInt() == 0 && (1..50).any { buf[sr / 4 + it].toInt() != 0 })
    }

    @Test fun volumesAreIndependent() {
        val sr = 48000
        val seq = Sequencer(sr).apply { bpm = 60; beats = 2; mainVol = 0f; accentVol = 1f }
        val buf = ShortArray(sr * 2)
        seq.render(buf) { _, _ -> }
        assert(buf.take(sr).any { it.toInt() != 0 }) { "acento deveria soar" }
        assert(buf.drop(sr).all { it.toInt() == 0 }) { "tempo normal deveria estar mudo" }
    }

    @Test fun countInRunsBeforeTheClickWithoutAGap() {
        val sr = 48000
        val seq = Sequencer(sr).apply { bpm = 120; beats = 3; countIn = 2; accents = intArrayOf(2, 2, 2) }
        seq.reset()
        val buf = ShortArray(1)
        val events = mutableListOf<Triple<Int, Int, Int>>()
        var heard = -1
        for (i in 0 until sr * 5) {
            seq.render(buf) { beat, count -> events += Triple(i, beat, count) }
            if (buf[0].toInt() != 0) heard = i
        }
        assertEquals(listOf(6, 5, 4, 3, 2, 1, 0, 0), events.take(8).map { it.third })
        assertEquals(listOf(0, 1, 2, 0, 1, 2, 0, 1), events.take(8).map { it.second })
        // o primeiro tempo do click cai exatamente um tempo depois do último da contagem
        assertEquals(sr / 2 * 6, events[6].first)
        // a contagem soa mesmo com os tempos mudos; depois dela, silêncio
        assert(heard in 1 until sr / 2 * 6) { "som em $heard" }
    }

    @Test fun silentBeatsAndVoices() {
        val sr = 48000
        for (v in 0..3) {
            val seq = Sequencer(sr).apply { bpm = 60; beats = 2; subdivision = 2; voice = v; accents = intArrayOf(0, 2) }
            val buf = ShortArray(sr * 2)
            seq.render(buf) { _, _ -> }
            assert(buf.take(sr).any { it.toInt() != 0 }) { "timbre $v deveria soar" }
            // o tempo mudo cala também a sua subdivisão (a cauda do click anterior acaba em 200 ms)
            assert(buf.drop(sr).all { it.toInt() == 0 }) { "tempo mudo soou no timbre $v" }
        }
    }
}
