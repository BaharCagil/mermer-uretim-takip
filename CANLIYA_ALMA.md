# Mermer ERP'yi canlıya alma

Uygulama **Render**'da, veritabanı **Azure SQL Database**'in Temel (Basic) planında çalışır. Temel plan ayda yaklaşık 4,90 $ tutar ve Azure for Students'ın 100 $ kredisinden düşer; kart gerekmez. Sonuçta hocalar `https://mermer-erp.onrender.com` gibi bir adresten, sizin bilgisayarınız kapalıyken de uygulamayı açabilir.

Uygulama kodunda tek değişiklik: canlı ortamda oturum çerezi yalnızca HTTPS üzerinden gönderilir (`api.py`). Bu iş için eklenen dosyalar:

| Dosya | Görevi |
| --- | --- |
| `kurulum_azure.py` | Veritabanını Azure SQL'e kurar; `--sifirla` ile örnek veriye geri döndürür |
| `render.yaml` | Render'a uygulamanın nasıl çalıştırılacağını söyler |
| `CANLIYA_ALMA.md` | Bu rehber |

Toplam süre: yaklaşık 45 dakika.

---

## 1. Azure hesabı (10 dk)

1. https://azure.microsoft.com/free/students adresine gidin, **okul e-postanızla** Azure for Students'a kaydolun. Kredi kartı istenmez.

## 2. Veritabanını oluşturun (10 dk)

1. https://portal.azure.com → üstteki aramaya **SQL databases** yazın → **Create**.
2. **Ücretsiz teklifi (Apply offer) uygulamayın.** Öğrenci aboneliğine açık bölgelerde (denenen: Austria East, Belgium Central) `ProvisioningDisabled` hatasıyla başarısız oluyor.
3. **Basics** sekmesi:
   - Resource group: **Create new** → `mermer-erp`
   - Database name: `MermerUretimVT`
   - Server: **Create new**
     - Server name: `mermer-erp-bahar` (dünyada tek olmalı; alınmışsa sonuna rakam ekleyin)
     - Location: öğrenci aboneliği yalnızca belirli bölgelere izin verir. Önce portalda **Policy → Assignments → Allowed resource deployment regions → Parameters** listesine bakın, oradan Avrupa'da bir bölge seçin (Frankfurt'a yakın olan daha hızlıdır). Bu projede **Austria East** kullanıldı; Germany West Central listede olsa da SQL sunucusuna kapalıydı. `RequestDisallowedByAzure` hatası, seçilen bölgenin listede olmadığı anlamına gelir.
     - Authentication method: **Use SQL authentication**
     - Server admin login: `mermeradmin`
     - Password: **yeni, uzun bir şifre.** Koddaki eski şifreyi (`Bahar_Sql_2026!`) kullanmayın; o şifre GitHub'da herkese açık.
   - Compute + storage → **Configure database** → Service tier: **Basic (5 DTU, 2 GB)**. Diğer katmanlar çok daha pahalıdır.
   - Backup storage redundancy: **Locally-redundant**
4. **Networking** sekmesi:
   - Connectivity method: **Public endpoint**
   - Allow Azure services and resources to access this server: **No**
   - Add current client IP address: **Yes** (kurulumu kendi bilgisayarınızdan yapacağız)
5. **Additional settings** sekmesi:
   - Collation: **Turkish_CI_AS** (Türkçe karakterler ve sıralama için şart)
6. **Review + create → Create.** Birkaç dakika sürer.

## 3. Veriyi Azure'a yükleyin (5 dk, kendi bilgisayarınızdan)

Proje klasöründe, sanal ortam açıkken:

```bash
export MSSQL_HOST=mermer-erp-bahar.database.windows.net
export MSSQL_USER=mermeradmin
export MSSQL_DB=MermerUretimVT

read -s MSSQL_SA_PASSWORD && export MSSQL_SA_PASSWORD   # şifreyi yazıp Enter'a basın (görünmez)

python3 kurulum_azure.py --sifirla
```

Sonunda `Kurulum tamamlandı: 1023 plaka, 134 kasa` yazmalı.

- **Bağlantı zaman aşımına uğrarsa:** 1 dakika bekleyip tekrar çalıştırın.
- **"Login failed" hatası alırsanız:** şifre yanlıştır; `read -s` satırını tekrarlayın ya da portalda SQL server → **Reset password** ile yenileyin.

Bu terminali kapatınca `export` ile girilen şifre de silinir; şifre hiçbir dosyaya yazılmaz.

## 4. Dosyaları GitHub'a gönderin (2 dk)

```bash
git add api.py README.md kurulum.py database kurulum_azure.py render.yaml CANLIYA_ALMA.md
git commit -m "deploy: Azure SQL + Render kurulumu"
git push
```

Şifre içeren hiçbir dosyayı (`.env` vb.) eklemeyin.

## 5. Render'da uygulamayı açın (10 dk)

1. https://render.com → **Get Started** → **GitHub ile giriş yapın.**
2. **New → Blueprint** → `mermer-uretim-takip` reposunu seçin. Render `render.yaml` dosyasını okuyup `mermer-erp` servisini hazırlar.
3. Sizden dört değer ister:

   | Anahtar | Değer |
   | --- | --- |
   | `MSSQL_HOST` | `mermer-erp-bahar.database.windows.net` |
   | `MSSQL_USER` | `mermeradmin` |
   | `MSSQL_SA_PASSWORD` | 2. adımdaki şifre |
   | `MSSQL_DB` | `MermerUretimVT` |

4. **Apply** → ilk kurulum birkaç dakika sürer. Bittiğinde servisin adresi görünür: `https://mermer-erp-xxxx.onrender.com`.

## 6. Azure'a Render'ın girişine izin verin (5 dk)

Bu adım yapılmadan uygulama açılır ama veriler gelmez.

1. Render'da servisinize girin → sağ üstte **Connect** → **Outbound** sekmesi → listedeki IP aralıklarını kopyalayın.
2. Azure portalında **SQL server** (`mermer-erp-bahar`) → **Security → Networking** → **Firewall rules** bölümüne her aralık için bir kural ekleyin → **Save**. Render aralıkları `216.24.60.0/24` biçiminde verir; Azure ise başlangıç ve bitiş ister: Start `216.24.60.0`, End `216.24.60.255` (bu yalnızca örnektir, kendi listenizi kullanın).
3. Render'da **Manual Deploy → Restart service**.

## 7. Test edin

Adresi açın, `admin` / `1234` ile girin; yönetici panelinde 2.771 m² stok görünmeli.

---

## Hocalara gönderilecek mesaj

> Mermer Üretim ve Stok Takip ERP projemizin canlı adresi: https://mermer-erp-xxxx.onrender.com
> Yönetici: admin / 1234 · Operatör: saha_isci / 0000
> Ücretsiz sunucuda çalıştığı için ilk açılışta 1–2 dakika beklemek gerekebilir; açılmazsa sayfayı yenileyin.
> Kaynak kod: https://github.com/BaharCagil/mermer-uretim-takip

## Bilmeniz gerekenler

- **Uyuma:** Render 15 dakika kullanılmayınca servisi uyutur, ilk açılış bu yüzden yavaştır. Veritabanı uyumaz.
- **Oturumlar:** Servis uyuyup uyandığında herkesin oturumu kapanır, yeniden giriş yapmak gerekir.
- **Veri bozulursa:** Demo hesapları herkese açık olduğu için biri veri ekleyip silebilir; kurallar yine de çalışır. Örnek veriye dönmek için 3. adımdaki komutu tekrar çalıştırın (önce kendi IP'niz Azure'da izinli olmalı).
- **Ücret:** Veritabanı ayda yaklaşık 4,90 $'ı öğrenci kredisinden harcar; silindiğinde harcama durur. Render ücretsiz planda çalışır.
- **Ödev bittikten sonra:** Demo şifreleri herkese açık olduğundan, hocalar incelemeyi bitirince Render servisini **Suspend** etmeniz ya da şifreleri değiştirmeniz önerilir.
