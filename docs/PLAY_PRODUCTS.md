# Fling Merge – Google Play uygulama içi ürünler

Bu dosya Google Play Console'a (Para kazanma > Ürünler > Uygulama içi ürünler) eklenecek ürünleri içerir.
Ürün ID'leri oyundaki koddaki ID'lerle birebir aynıdır (`scripts/monetization/monetization_config.gd`). ID'leri değiştirmeyin, yoksa satın alma oyunda çalışmaz.

## Notlar

- Google Play'de ürün türü ayrımı yoktur: hepsi "tek seferlik ürün" olarak eklenir. Tüketilebilir (coin) ürünleri oyun satın alma sonrası kendisi tüketir.
- Fiyatlar ABD doları (USD) temel fiyatıdır. Play Console "fiyatları otomatik dönüştür" ile diğer ülkelere (Türkiye dahil) yerel fiyat önerir.
- Başlık en fazla 55, açıklama en fazla 200 karakter.
- Oyun çocuklara uygun (Aileler politikası): açıklamalarda baskı veya aciliyet ifadesi yok.
- Ürün durumu: Etkin (Active).

## Tüketilebilir ürünler – Merge Coin paketleri

| Ürün ID | Fiyat (USD) | Başlık (TR) | Açıklama (TR) | Title (EN) | Description (EN) |
|---|---|---|---|---|---|
| merge_coins_500 | 0.99 | Küçük Coin Kesesi | 500 Merge Coin. Temalar ve görünümler için kullanabilirsin. | Pouch of Coins | 500 Merge Coins to spend on themes and styles. |
| merge_coins_1200 | 1.99 | Coin Torbası | 1.200 Merge Coin. Temalar ve görünümler için kullanabilirsin. | Bag of Coins | 1,200 Merge Coins to spend on themes and styles. |
| merge_coins_3000 | 4.99 | Coin Sandığı | 3.000 Merge Coin. Temalar ve görünümler için kullanabilirsin. | Chest of Coins | 3,000 Merge Coins to spend on themes and styles. |
| merge_coins_7000 | 9.99 | Coin Kasası | 7.000 Merge Coin. Temalar ve görünümler için kullanabilirsin. | Vault of Coins | 7,000 Merge Coins to spend on themes and styles. |
| merge_coins_15000 | 19.99 | Coin Dağı | 15.000 Merge Coin. Temalar ve görünümler için kullanabilirsin. | Mountain of Coins | 15,000 Merge Coins to spend on themes and styles. |

## Kalıcı ürünler

| Ürün ID | Fiyat (USD) | Başlık (TR) | Açıklama (TR) | Title (EN) | Description (EN) |
|---|---|---|---|---|---|
| remove_ads | 2.99 | Reklamları Kaldır | Oyun aralarındaki reklamları kalıcı olarak kaldırır. İsteğe bağlı ödüllü reklamlar kullanılabilir kalır. | Remove Ads | Permanently removes ads between games. Optional reward ads stay available. |
| premium_fruit_theme | 1.99 | Meyve Teması | Meyve temasını kalıcı olarak açar. | Fruit Theme | Permanently unlocks the Fruit theme. |
| premium_drink_theme | 1.99 | İçecek Teması | İçecek temasını kalıcı olarak açar. | Drink Theme | Permanently unlocks the Drink theme. |
| premium_sweet_theme | 1.99 | Tatlı Teması | Tatlı temasını kalıcı olarak açar. | Sweet Theme | Permanently unlocks the Sweet theme. |
| premium_animal_theme | 1.99 | Hayvan Teması | Hayvan temasını kalıcı olarak açar. | Animal Theme | Permanently unlocks the Animal theme. |

## İsteğe bağlı görünüm paketleri (kalıcı)

| Ürün ID | Fiyat (USD) | Başlık (TR) | Açıklama (TR) | Title (EN) | Description (EN) |
|---|---|---|---|---|---|
| golden_collection | 2.99 | Altın Koleksiyon | Altın Kenar kavanoz ve Gün Batımı arka planı. | Golden Collection | Gold Rim jar and Sunset background. |
| rainbow_collection | 2.99 | Gökkuşağı Koleksiyonu | Neon top görünümü ve Işıltı izi. | Rainbow Collection | Neon orb skin and Sparkle trail. |
| legendary_collection | 4.99 | Efsanevi Koleksiyon | Dört premium temanın hepsi: Meyve, İçecek, Tatlı ve Hayvan. | Legendary Collection | All four premium themes: Fruit, Drink, Sweet and Animal. |

## Yapay zekaya verilecek talimat (kopyala-yapıştır)

```text
Google Play Console'da "Fling Merge" uygulamasına aşağıdaki 13 tek seferlik uygulama içi ürünü ekle.
Ürün ID'lerini aynen kullan, değiştirme. Varsayılan dil Türkçe (tr-TR), ek dil İngilizce (en-US).
Temel fiyat USD; diğer ülkelerin fiyatlarını Play'in otomatik dönüştürmesiyle doldur. Tüm ürünler Etkin olsun.

ID | USD | TR başlık | TR açıklama | EN title | EN description
merge_coins_500 | 0.99 | Küçük Coin Kesesi | 500 Merge Coin. Temalar ve görünümler için kullanabilirsin. | Pouch of Coins | 500 Merge Coins to spend on themes and styles.
merge_coins_1200 | 1.99 | Coin Torbası | 1.200 Merge Coin. Temalar ve görünümler için kullanabilirsin. | Bag of Coins | 1,200 Merge Coins to spend on themes and styles.
merge_coins_3000 | 4.99 | Coin Sandığı | 3.000 Merge Coin. Temalar ve görünümler için kullanabilirsin. | Chest of Coins | 3,000 Merge Coins to spend on themes and styles.
merge_coins_7000 | 9.99 | Coin Kasası | 7.000 Merge Coin. Temalar ve görünümler için kullanabilirsin. | Vault of Coins | 7,000 Merge Coins to spend on themes and styles.
merge_coins_15000 | 19.99 | Coin Dağı | 15.000 Merge Coin. Temalar ve görünümler için kullanabilirsin. | Mountain of Coins | 15,000 Merge Coins to spend on themes and styles.
remove_ads | 2.99 | Reklamları Kaldır | Oyun aralarındaki reklamları kalıcı olarak kaldırır. İsteğe bağlı ödüllü reklamlar kullanılabilir kalır. | Remove Ads | Permanently removes ads between games. Optional reward ads stay available.
premium_fruit_theme | 1.99 | Meyve Teması | Meyve temasını kalıcı olarak açar. | Fruit Theme | Permanently unlocks the Fruit theme.
premium_drink_theme | 1.99 | İçecek Teması | İçecek temasını kalıcı olarak açar. | Drink Theme | Permanently unlocks the Drink theme.
premium_sweet_theme | 1.99 | Tatlı Teması | Tatlı temasını kalıcı olarak açar. | Sweet Theme | Permanently unlocks the Sweet theme.
premium_animal_theme | 1.99 | Hayvan Teması | Hayvan temasını kalıcı olarak açar. | Animal Theme | Permanently unlocks the Animal theme.
golden_collection | 2.99 | Altın Koleksiyon | Altın Kenar kavanoz ve Gün Batımı arka planı. | Golden Collection | Gold Rim jar and Sunset background.
rainbow_collection | 2.99 | Gökkuşağı Koleksiyonu | Neon top görünümü ve Işıltı izi. | Rainbow Collection | Neon orb skin and Sparkle trail.
legendary_collection | 4.99 | Efsanevi Koleksiyon | Dört premium temanın hepsi: Meyve, İçecek, Tatlı ve Hayvan. | Legendary Collection | All four premium themes: Fruit, Drink, Sweet and Animal.
```

## App Store

App Store (iOS) tarafında yalnızca `remove_ads` satılır (2,99 USD, kalıcı / Non-Consumable). Coin paketleri, temalar ve koleksiyonlar iOS mağazasında listelenmez; oyuncular temaları ve kozmetikleri oyunda kazandıkları coinlerle açar.
