# mcank-news

Günde iki sayı çıkan kişisel gazete: **Sabah Sayısı 08:00**, **Akşam Sayısı 20:00**.
Her sayı, bir önceki sayıdan beri çıkan bütün haberleri toplar. Rockets/Şengün, Galatasaray ve Godot önde gelir.

İki parçası var:

- `pipeline/` haberleri toplar, özetler ve `public/issues/` altına JSON yazar (Python).
- Godot projesi bu JSON'u okur ve gösterir (dikey, dokunmatik, gündüz/gece).

## Bilgisayarda kullanma

1. `sayi-uret.bat` dosyasına çift tıkla. İlk çalıştırmada gerekli paketleri kurar, sonra yeni sayıyı üretir.
2. Godot'ta projeyi çalıştır (F5). Adres ayarlı değilse uygulama `public/issues/` klasörünü okur.
   Uygulama açıkken yeni sayı ürettiysen sağ üstteki yenile düğmesine bas.

## Ayrıntılı Türkçe özetler (ücretsiz anahtar)

Anahtar yoksa sayı yine çıkar, ama haberler kaynağın kendi başlığı ve kısa girişiyle gelir; yabancı
kaynaklar İngilizce kalır. Ayrıntılı Türkçe anlatım, "Öne çıkan bilgiler" ve aynı haberlerin
birleştirilmesi için:

1. <https://aistudio.google.com/apikey> adresinden ücretsiz Gemini anahtarı al.
2. `pipeline/.env.example` dosyasını `pipeline/.env` adıyla kopyala, `GEMINI_API_KEY=` satırına yapıştır.
   `.env` depoya gönderilmez.
3. İsteğe bağlı yedek: <https://console.groq.com/keys> → `GROQ_API_KEY`.

Model adları değişirse `.env` içine `GEMINI_MODEL=` ya da `GROQ_MODEL=` satırı ekle.

## Otomatik sayı (GitHub)

1. <https://github.com/new> adresinde `mcank-news` adında **açık** ve boş bir depo aç, bu klasörü oraya gönder.
2. Settings → Secrets and variables → Actions: `GEMINI_API_KEY` (isteğe bağlı `GROQ_API_KEY`).
3. Settings → Pages → Source: **GitHub Actions**.
4. Actions → "Sayı üret" → Run workflow.

Üretim 07:20 ve 19:20'de başlar; GitHub zamanlayıcısı gecikse de sayı saatine yetişsin diye pay bırakıldı.
Uygulamanın baktığı adres Project Settings → (Advanced) `mcank_news/issues_base_url` içindedir.
Godot'tan çalıştırınca bu adres yerine bilgisayardaki `public/issues/` okunur.

## Telefon (APK)

Project → Export → Android → Export Project, çıktı `build/mcank-news.apk`. İçinde `sample/first-issue.json`
sayısı gömülüdür; ilk açılışta internet olmasa da okunacak haber olur. Yeni sürümü eskisinin üstüne kurmak
için Export penceresinde `version/code` değerini artır.

## Kaynak ekleme

`pipeline/sources.json` içinde ilgili alt bölümün `feeds` listesine bir satır ekle. `focus` listesi öne
çıkarılacak konuları, `max` alt bölümdeki en fazla haber sayısını belirler.

## Parçaları tek tek deneme

`pipeline/` klasöründe, `.venv\Scripts\python` ile:

| Komut | Ne gösterir |
| --- | --- |
| `fetch.py nba` | NBA için toplanan ham haberler |
| `scores.py` | Skorlar, takım kartları, Şengün'ün istatistikleri |
| `summarize.py futbol` | Futbolun özetlenmiş haberleri |
| `build_issue.py` | Tam sayı |

Uygulama testi: `godot --headless --path . res://tests/SmokeTest.tscn -- --sample`

## Bilinen sınırlar

- Reddit, anahtarsız isteği çoğu zaman reddeder. O zaman "Ne diyorlar?" kutusu görünmez, sayı etkilenmez.
- Skorlar ESPN'in resmi olmayan ucundan gelir. Biçim değişirse skor şeridi boş kalır, haberler etkilenmez.
- Özetler haberin yerine geçmez; her haberde kaynak bağlantısı vardır.
