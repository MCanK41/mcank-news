class_name TrText
## Türkçe metin ve tarih yardımcıları.

const MONTHS: PackedStringArray = ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran",
	"Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"]
const DAYS: PackedStringArray = ["Pazar", "Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi"]
const DAYS_SHORT: PackedStringArray = ["Paz", "Pzt", "Sal", "Çar", "Per", "Cum", "Cmt"]
const TURKEY_OFFSET := 3 * 3600


## to_upper() "i" harfini "I" yapar; Türkçede "İ" olmalı.
static func upper(text: String) -> String:
	return text.replace("i", "İ").replace("ı", "I").to_upper()


## ISO 8601 ("2026-12-13T07:00:00+03:00", saniyesiz de olur) -> unix zamanı. Okunamazsa 0.
static func to_unix(iso: String) -> int:
	var found := RegEx.create_from_string(
		"^(\\d{4}-\\d\\d-\\d\\dT\\d\\d:\\d\\d)(:\\d\\d)?[.\\d]*(?:Z|([+-])(\\d\\d):?(\\d\\d))?$").search(iso)
	if found == null:
		return 0
	var seconds := found.get_string(2) if not found.get_string(2).is_empty() else ":00"
	var unix := int(Time.get_unix_time_from_datetime_string(found.get_string(1) + seconds))
	var offset := int(found.get_string(4)) * 3600 + int(found.get_string(5)) * 60
	return unix + offset if found.get_string(3) == "-" else unix - offset


static func _turkey_date(iso: String) -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(to_unix(iso) + TURKEY_OFFSET)


## "12 Aralık Cumartesi"
static func day(iso: String) -> String:
	var d := _turkey_date(iso)
	return "%d %s %s" % [d["day"], MONTHS[d["month"] - 1], DAYS[d["weekday"]]]


## "12 Ara Cmt"
static func short_day(iso: String) -> String:
	var d := _turkey_date(iso)
	return "%d %s %s" % [d["day"], MONTHS[d["month"] - 1].left(3), DAYS_SHORT[d["weekday"]]]


## "02:10"
static func clock(iso: String) -> String:
	var d := _turkey_date(iso)
	return "%02d:%02d" % [d["hour"], d["minute"]]


static func minutes_clock(minutes: int) -> String:
	return "%02d:%02d" % [minutes / 60, minutes % 60]


static func edition_name(edition: String) -> String:
	return "Akşam Sayısı" if edition == "aksam" else "Sabah Sayısı"
