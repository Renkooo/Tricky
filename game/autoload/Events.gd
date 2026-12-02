extends Node
## Global signal bus — ONLY for truly cross-module events (docs/03_ARCHITECTURE.md §4).

@warning_ignore_start("unused_signal")
signal match_started
signal round_finished(ranking: Array[int])
signal player_joined(peer_id: int)
signal chaos_announced(event_id: String)
signal spell_cast(caster_id: int, spell_id: String, target_ids: Array[int])
@warning_ignore_restore("unused_signal")
