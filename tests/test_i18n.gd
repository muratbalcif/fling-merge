## Turkish localization: setting persists, format keys keep their placeholders, locale switches.
extends "res://tests/test_case.gd"

func test_language_saved_and_loaded() -> void:
	GameState.language = "tr"
	GameState.save_stats()
	GameState.language = ""
	GameState.load_stats()
	check(GameState.language == "tr", "language not persisted")
	GameState.language = ""
	GameState.save_stats()

func test_turkish_translation_applies() -> void:
	L.apply("tr")
	check(L.t("Play") == "Oyna", "Play not translated")
	check(L.t("Best %d") % 5 == "En iyi 5", "format key not translated")
	L.apply("en")
	check(L.t("Play") == "Play", "english should be source")
	check(L.t("Atla") == "Skip", "intro strings should be english")

func test_format_placeholders_match() -> void:
	for k in TrStrings.TR:
		check(k.count("%d") == TrStrings.TR[k].count("%d") and k.count("%s") == TrStrings.TR[k].count("%s"), "placeholder mismatch: " + k)
