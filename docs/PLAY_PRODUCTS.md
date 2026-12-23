# Fling Merge – mağaza ürünleri

Google Play ve App Store'da tek ürün satılır. Ürün ID'si koddakiyle birebir aynı olmalıdır (`scripts/monetization/monetization_config.gd`).

| Ürün ID | Tür | Fiyat (USD) | Başlık (TR) | Açıklama (TR) | Title (EN) | Description (EN) |
|---|---|---|---|---|---|---|
| remove_ads | Play: tek seferlik ürün, App Store: Non-Consumable | 2.99 | Reklamları Kaldır | Oyun aralarındaki reklamları kalıcı olarak kaldırır. İsteğe bağlı ödüllü reklamlar kullanılabilir kalır. | Remove Ads | Permanently removes ads between games. Optional reward ads stay available. |

- Temalar ve koleksiyonlar ücretsizdir, coinler yalnızca oynayarak kazanılır.
- Daha önce oluşturulan `merge_coins_*`, `premium_*_theme` ve `*_collection` ürünleri iki mağazada da satıştan kaldırılmalıdır.
- Fiyat ABD doları temel fiyatıdır; mağazalar diğer ülkelere (Türkiye dahil) yerel fiyat önerir.
