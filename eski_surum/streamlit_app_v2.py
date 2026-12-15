"""
Mermer Üretim ve Stok Takip ERP — Streamlit arayüzü
VTYS Dönem Projesi · Bahar Çağıl (250291001) · Asya Berker (250291017)

Arayüz yalnızca SUNUM katmanıdır: tüm iş kuralları, doğrulamalar ve
transaction'lar SQL Server'daki saklı yordam ve trigger'larda çalışır.
"""
from datetime import date

import altair as alt
import pandas as pd
import streamlit as st

from db_connection import sorgu, yordam

st.set_page_config(page_title="Mermer ERP", page_icon="🪨", layout="wide")

# --- LÜKS MERMER & ELAZIĞ VİŞNESİ KURUMSAL CSS ---
st.markdown("""
<style>
    /* Ana Sayfa: Koyu Damarlı Açık Mermer Dokusu */
    .stApp {
        background: radial-gradient(circle at 15% 20%, #f7f4f2 0%, #ece5e1 50%, #dfd5cf 100%) !important;
        color: #222222;
        font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
    }
    
    /* Sol Menü (Sidebar): Derin Elazığ Vişnesi / Bordo Arka Plan */
    [data-testid="stSidebar"] {
        background: linear-gradient(180deg, #420b12 0%, #2b060b 100%) !important;
    }
    [data-testid="stSidebar"] * {
        color: #fce8eb !important;
    }

    /* Selectbox (Açılır Liste) Okunabilirlik Düzeltmesi */
    div[data-baseweb="select"] > div {
        background-color: #ffffff !important;
        color: #1a1a1a !important;
        font-weight: 600 !important;
    }
    div[data-baseweb="select"] span {
        color: #1a1a1a !important;
    }
    
    /* Metrik Kartları: Lüks Cam Efekti (Glassmorphism) ve Vişne Vurgusu */
    [data-testid="stMetric"] {
        background: rgba(255, 255, 255, 0.75) !important;
        border: 1px solid rgba(106, 17, 40, 0.2) !important;
        border-left: 6px solid #6A1128 !important;
        border-radius: 12px !important;
        padding: 16px 20px !important;
        box-shadow: 0 8px 24px rgba(106, 17, 40, 0.08) !important;
        backdrop-filter: blur(8px);
    }
    [data-testid="stMetricLabel"] {
        font-size: 0.95rem !important;
        font-weight: 600 !important;
        color: #555555 !important;
    }
    [data-testid="stMetricValue"] {
        color: #420b12 !important;
        font-weight: 800 !important;
        font-size: 2rem !important;
    }

    /* Butonlar: Elazığ Vişnesi Dolgulu, Gölge Efektli Kurumsal Buton */
    .stButton>button {
        background: linear-gradient(135deg, #6A1128 0%, #4a0b1b 100%) !important;
        color: #ffffff !important;
        border: none !important;
        border-radius: 8px !important;
        font-weight: 600 !important;
        padding: 10px 24px !important;
        box-shadow: 0 4px 14px rgba(106, 17, 40, 0.35) !important;
        transition: all 0.2s ease-in-out;
    }
    .stButton>button:hover {
        background: linear-gradient(135deg, #7e1531 0%, #580c20 100%) !important;
        box-shadow: 0 6px 20px rgba(106, 17, 40, 0.5) !important;
        transform: translateY(-1px);
    }

    /* Tablolar (Dataframe) ve Konteynerlar */
    [data-testid="stDataFrame"] {
        border-radius: 10px;
        overflow: hidden;
        border: 1px solid #d4c7c0;
        box-shadow: 0 4px 16px rgba(0,0,0,0.04);
        background: #ffffff;
    }

    /* Başlık Çizgileri */
    h1, h2, h3 {
        color: #3b080f !important;
        letter-spacing: -0.5px;
    }
</style>
""", unsafe_allow_html=True)

# =====================================================================
# YARDIMCILAR
# =====================================================================
def kullanici():
    return st.session_state.get("kullanici")


def calistir(ad, basari_mesaji, ikon="✅", **params):
    """Saklı yordamı çalıştırır; başarıda mesajı bir sonraki çizime taşır, hatada gösterir."""
    ok, df, hata = yordam(ad, kullanici(), **params)
    if ok:
        st.session_state["bildirim"] = (basari_mesaji(df) if callable(basari_mesaji) else basari_mesaji, ikon)
        st.rerun()
    else:
        st.error(f"İşlem veritabanı tarafından reddedildi: {hata}")
    return ok, df


def tablo(df, **kw):
    if df.empty:
        st.info("Kayıt bulunamadı.")
    else:
        st.dataframe(df, width="stretch", hide_index=True, **kw)


def renkler():
    df = sorgu("SELECT TurAdi, RenkKodu FROM dbo.MermerTurleri ORDER BY TurID")
    return alt.Scale(domain=df["TurAdi"].tolist(), range=df["RenkKodu"].tolist()) if not df.empty else alt.Undefined


def tl(x):
    return f"{x:,.0f} ₺".replace(",", ".")


# =====================================================================
# GİRİŞ (sp_KullaniciGiris — parametreli, şifre özeti ile)
# =====================================================================
if "kullanici" not in st.session_state:
    st.session_state.update(kullanici=None, yetki=None, ad_soyad=None)

if not kullanici():
    st.markdown("<h1 style='text-align:center'>🪨 Mermer Üretim ERP</h1>", unsafe_allow_html=True)
    st.markdown("<p style='text-align:center'>Sisteme erişmek için giriş yapınız.</p>", unsafe_allow_html=True)
    _, orta, _ = st.columns([1, 2, 1])
    with orta, st.form("giris"):
        k_adi = st.text_input("Kullanıcı Adı")
        sifre = st.text_input("Şifre", type="password")
        if st.form_submit_button("Giriş Yap", use_container_width=True):
            ok, df, hata = yordam("sp_KullaniciGiris", KullaniciAdi=k_adi, Sifre=sifre)
            if ok and not df.empty:
                st.session_state.update(kullanici=df.iloc[0]["KullaniciAdi"],
                                        yetki=df.iloc[0]["Yetki"], ad_soyad=df.iloc[0]["AdSoyad"])
                st.rerun()
            else:
                st.error(hata or "Giriş başarısız.")
    st.stop()

# Bir önceki işlemden kalan bildirim
if st.session_state.get("bildirim"):
    metin, ikon = st.session_state.pop("bildirim")
    st.toast(metin, icon=ikon)

# =====================================================================
# MENÜ
# =====================================================================
st.sidebar.markdown(f"### 👤 {st.session_state['ad_soyad']}")
st.sidebar.caption(f"Yetki: {st.session_state['yetki']}")
YONETICI = st.session_state["yetki"] == "Yönetici"
menu = (["📊 Yönetici Paneli"] if YONETICI else []) + \
       ["🪨 Blok Kabul", "🔪 Plaka Kesim", "📦 Kasalama"] + \
       (["🚚 Sipariş ve Sevkiyat", "📈 Raporlar", "🗄️ Veritabanı ve Log"] if YONETICI else [])
secim = st.sidebar.radio("Modüller", menu, label_visibility="collapsed")
st.sidebar.divider()
if st.sidebar.button("🚪 Çıkış Yap", use_container_width=True):
    st.session_state.update(kullanici=None, yetki=None, ad_soyad=None)
    st.rerun()

TURLER = sorgu("SELECT TurID, TurAdi, SatisFiyati_m2 FROM dbo.MermerTurleri ORDER BY TurID")
TUR_ID = dict(zip(TURLER["TurAdi"], TURLER["TurID"])) if not TURLER.empty else {}

# =====================================================================
# 0. YÖNETİCİ PANELİ
# =====================================================================
if secim == "📊 Yönetici Paneli":
    st.title("📊 Yönetici Paneli")
    _, oz, _ = yordam("sp_DashboardOzet")
    if oz.empty:
        st.error("Veritabanına bağlanılamadı. Docker konteynerinin çalıştığından emin olun.")
        st.stop()
    o = oz.iloc[0]
    c = st.columns(4)
    c[0].metric("Satılabilir stok", f"{o.SatilabilirStok_m2:,.0f} m²", f"{int(o.StoktakiPlaka)} plaka açıkta")
    c[1].metric("Stok değeri (tahmini)", tl(o.StokDegeri_TL), "kalite katsayılı", delta_color="off")
    c[2].metric("Ortalama fire", f"%{o.OrtalamaFire:.1f}", "kesilen bloklarda", delta_color="off")
    c[3].metric("Sevk edilen ciro", tl(o.SevkEdilenCiro_TL))
    c = st.columns(4)
    c[0].metric("Kesim bekleyen blok", f"{int(o.BekleyenBlok)}", f"{o.BekleyenTon:.1f} ton", delta_color="off")
    c[1].metric("Sevke hazır kasa", f"{int(o.SevkeHazirKasa)}")
    c[2].metric("Açık sipariş", f"{int(o.AcikSiparis)}")
    c[3].metric("Plaka (stokta)", f"{int(o.StoktakiPlaka)}")
    st.divider()

    sol, sag = st.columns([3, 2])
    with sol:
        st.subheader("Aylık üretim (m²)")
        df = sorgu("""SELECT DATEFROMPARTS(YEAR(p.KesimTarihi), MONTH(p.KesimTarihi), 1) AS Ay,
                             t.TurAdi, SUM(p.Alan_m2) AS Uretim_m2
                      FROM dbo.Plakalar p JOIN dbo.Bloklar b ON b.BlokID = p.BlokID
                      JOIN dbo.MermerTurleri t ON t.TurID = b.TurID
                      GROUP BY DATEFROMPARTS(YEAR(p.KesimTarihi), MONTH(p.KesimTarihi), 1), t.TurAdi""")
        if not df.empty:
            df["Ay"] = pd.to_datetime(df["Ay"])
            st.altair_chart(alt.Chart(df).mark_bar().encode(
                x=alt.X("yearmonth(Ay):O", title=None),
                y=alt.Y("sum(Uretim_m2):Q", title="m²"),
                color=alt.Color("TurAdi:N", scale=renkler(), title="Tür"),
                tooltip=["TurAdi", alt.Tooltip("Uretim_m2:Q", format=",.1f")]).properties(height=320),
                use_container_width=True)
    with sag:
        st.subheader("Türe göre fire oranı (%)")
        df = sorgu("""SELECT TurAdi, AVG(FireOrani_Yuzde) AS Fire FROM dbo.vw_UretimVerimlilikRaporu
                      WHERE FireOrani_Yuzde IS NOT NULL GROUP BY TurAdi""")
        if not df.empty:
            st.altair_chart(alt.Chart(df).mark_bar().encode(
                y=alt.Y("TurAdi:N", sort="-x", title=None),
                x=alt.X("Fire:Q", title="%"),
                color=alt.Color("TurAdi:N", scale=renkler(), legend=None),
                tooltip=["TurAdi", alt.Tooltip("Fire:Q", format=".1f")]).properties(height=320),
                use_container_width=True)

    sol, sag = st.columns([2, 3])
    with sol:
        st.subheader("Satılabilir stok (m²)")
        df = sorgu("SELECT TurAdi, Durum, SUM(Toplam_m2) AS m2 FROM dbo.vw_StokDurumu GROUP BY TurAdi, Durum")
        if not df.empty:
            st.altair_chart(alt.Chart(df).mark_bar().encode(
                y=alt.Y("TurAdi:N", title=None), x=alt.X("sum(m2):Q", title="m²"),
                color=alt.Color("Durum:N", scale=alt.Scale(domain=["Stokta", "Kasalandı"],
                                                          range=["#C9A9A6", "#6A1128"])),
                tooltip=["TurAdi", "Durum", alt.Tooltip("m2:Q", format=",.1f")]).properties(height=260),
                use_container_width=True)
    with sag:
        st.subheader("Açık siparişler")
        tablo(sorgu("""SELECT FirmaAdi AS Müşteri, TurAdi AS Tür, Talep_m2 AS [Talep m²],
                              SevkEdilen_m2 AS [Sevk m²], Kalan_m2 AS [Kalan m²], Durum
                       FROM dbo.vw_SiparisTakip WHERE Durum IN (N'Bekliyor', N'Kısmi Sevk')
                       ORDER BY SiparisTarihi"""))

# =====================================================================
# 1. BLOK KABUL
# =====================================================================
elif secim == "🪨 Blok Kabul":
    st.title("🪨 Blok Kabul")
    st.caption("Kayıt `sp_BlokKabul` yordamıyla yapılır; ağırlık boş bırakılırsa yoğunluk × hacim ile hesaplanır.")
    ocaklar = sorgu("SELECT OcakID, CONCAT(OcakAdi, N' (', Il, N')') AS Ad FROM dbo.Ocaklar ORDER BY OcakID")
    with st.form("blok"):
        c1, c2, c3 = st.columns(3)
        kod = c1.text_input("Blok kodu", value=f"BLK-{date.today():%y}-")
        tur = c1.selectbox("Mermer türü", list(TUR_ID))
        ocak = c1.selectbox("Ocak", ocaklar["Ad"].tolist() if not ocaklar.empty else [])
        en = c2.number_input("En (cm)", 50, 400, 160)
        boy = c2.number_input("Boy (cm)", 50, 400, 290)
        yuk = c2.number_input("Yükseklik (cm)", 50, 300, 150)
        fiyat = c3.number_input("Alış fiyatı (₺)", 0.0, value=120000.0, step=1000.0)
        oto = c3.checkbox("Ağırlığı otomatik hesapla", value=True)
        agirlik = c3.number_input("Ağırlık (ton)", 0.1, 100.0, 18.0, disabled=oto)
        tarih = c3.date_input("Geliş tarihi", value=date.today())
        st.info(f"Hacim: **{en * boy * yuk / 1e6:.3f} m³**")
        if st.form_submit_button("➕ Bloğu kaydet"):
            ocak_id = int(ocaklar.loc[ocaklar["Ad"] == ocak, "OcakID"].iloc[0])
            calistir("sp_BlokKabul", lambda d: f"{kod} kaydedildi · {d.iloc[0]['Agirlik_Ton']} ton", "🪨",
                     BlokKod=kod, TurID=TUR_ID[tur], OcakID=ocak_id, En_cm=en, Boy_cm=boy,
                     Yukseklik_cm=yuk, AlisFiyati=fiyat, Agirlik_Ton=None if oto else agirlik,
                     GelisTarihi=tarih)
    st.subheader("Bloklar ve verimlilik (vw_UretimVerimlilikRaporu)")
    tablo(sorgu("""SELECT BlokKod, TurAdi AS Tür, OcakAdi AS Ocak, GelisTarihi AS Geliş, Hacim_m3 AS [Hacim m³],
                          Agirlik_Ton AS Ton, Durum, PlakaSayisi AS Plaka, Uretilen_m2 AS [Üretim m²],
                          FireOrani_Yuzde AS [Fire (yüzde)]
                   FROM dbo.vw_UretimVerimlilikRaporu ORDER BY GelisTarihi DESC"""))

# =====================================================================
# 2. PLAKA KESİM
# =====================================================================
elif secim == "🔪 Plaka Kesim":
    st.title("🔪 Plaka Kesim")
    st.caption("`sp_PlakaKes` tek transaction'da N plaka üretir. Kesilen hacim blok hacminin %95'ini aşarsa işlem tamamen geri alınır.")
    bloklar = sorgu("""SELECT BlokID, BlokKod, TurAdi, Hacim_m3, Durum, PlakaSayisi, FireOrani_Yuzde
                       FROM dbo.vw_UretimVerimlilikRaporu ORDER BY CASE Durum WHEN N'Ham' THEN 0 ELSE 1 END, BlokKod DESC""")
    if bloklar.empty:
        st.warning("Kayıtlı blok yok.")
        st.stop()
    etiket = bloklar.apply(lambda r: f"{r.BlokKod} · {r.TurAdi} · {r.Durum} ({r.PlakaSayisi} plaka)", axis=1)
    sec = st.selectbox("Kesilecek blok", range(len(bloklar)), format_func=lambda i: etiket[i])
    b = bloklar.iloc[sec]
    blok = sorgu("SELECT En_cm, Boy_cm, Yukseklik_cm, Hacim_m3 FROM dbo.Bloklar WHERE BlokID = %s", (int(b.BlokID),)).iloc[0]
    kullanilan = sorgu("SELECT ISNULL(SUM(Alan_m2*Kalinlik_cm/100.0),0) AS V FROM dbo.Plakalar WHERE BlokID=%s",
                       (int(b.BlokID),)).iloc[0]["V"]
    c = st.columns(4)
    c[0].metric("Blok ölçüsü", f"{blok.En_cm:.0f}×{blok.Boy_cm:.0f}×{blok.Yukseklik_cm:.0f}")
    c[1].metric("Hacim", f"{blok.Hacim_m3:.2f} m³")
    c[2].metric("Kullanılan hacim", f"{kullanilan:.2f} m³")
    c[3].metric("Mevcut fire", "—" if pd.isna(b.FireOrani_Yuzde) else f"%{b.FireOrani_Yuzde:.1f}")

    with st.form("kesim"):
        c1, c2, c3 = st.columns(3)
        adet = c1.number_input("Adet", 1, 200, 10)
        kal = c1.selectbox("Kalınlık (cm)", [2.0, 3.0, 4.0, 5.0])
        en = c2.number_input("Plaka en (cm)", 10.0, 400.0, float(blok.Yukseklik_cm - 10))
        boy = c2.number_input("Plaka boy (cm)", 10.0, 400.0, float(blok.Boy_cm - 10))
        yuzey = c3.selectbox("Yüzey işlemi", ["Cilalı", "Honlu", "Eskitme", "Ham"])
        kalite = c3.selectbox("Kalite sınıfı", ["A", "B", "C"])
        yeni = adet * en * boy / 1e4 * kal / 100
        st.info(f"Bu kesim: **{adet * en * boy / 1e4:.2f} m²**, {yeni:.3f} m³ · "
                f"kullanılabilir kalan hacim: **{blok.Hacim_m3 * 0.95 - kullanilan:.3f} m³**")
        if st.form_submit_button("🔪 Kesimi kaydet"):
            calistir("sp_PlakaKes",
                     lambda d: f"{int(d.iloc[0]['KesilenAdet'])} plaka kesildi · fire %{d.iloc[0]['GuncelFireOrani']:.1f}",
                     "🔪", BlokID=int(b.BlokID), Adet=adet, Kalinlik_cm=kal, En_cm=en, Boy_cm=boy,
                     YuzeyIslemi=yuzey, KaliteSinifi=kalite)
    st.subheader(f"{b.BlokKod} bloğunun plakaları (fn_BlokPlakalari)")
    tablo(sorgu("SELECT * FROM dbo.fn_BlokPlakalari(%s) ORDER BY PlakaKod", (int(b.BlokID),)))

# =====================================================================
# 3. KASALAMA
# =====================================================================
elif secim == "📦 Kasalama":
    st.title("📦 Kasalama")
    st.caption("`sp_PlakaKasala` 5 kuralı denetler: plaka stokta mı, kasa açık mı, tür aynı mı, kapasite yetiyor mu. "
               "Kasa %90 dolunca `trg_KasaKapasiteKontrol` kasayı otomatik kapatır.")
    sol, sag = st.columns([1, 2])
    with sol:
        st.subheader("Kasa işlemleri")
        kap = st.number_input("Yeni kasa kapasitesi (m²)", 5, 60, 30)
        if st.button("📦 Yeni kasa aç", use_container_width=True):
            calistir("sp_KasaAc", lambda d: f"{d.iloc[0]['KasaKod']} açıldı", "📦", Kapasite_m2=kap)
        acik = sorgu("SELECT KasaID, KasaKod, ToplamPlakaSayisi FROM dbo.Kasalar WHERE Durum = N'Açık' ORDER BY KasaID")
        dolu_acik = acik[acik.ToplamPlakaSayisi > 0] if not acik.empty else acik
        if not dolu_acik.empty:
            kapat = st.selectbox("Elle kapatılacak kasa", dolu_acik["KasaKod"])
            if st.button("🔒 Kasayı kapat", use_container_width=True):
                kid = int(dolu_acik.loc[dolu_acik.KasaKod == kapat, "KasaID"].iloc[0])
                calistir("sp_KasaKapat", f"{kapat} kapatıldı", "🔒", KasaID=kid)

    with sag:
        st.subheader("Plakayı kasaya yerleştir")
        kasalar = sorgu("""SELECT k.KasaID, k.KasaKod, k.TurID, ISNULL(t.TurAdi, N'(boş)') AS TurAdi,
                                  k.ToplamAlan_m2, k.Kapasite_m2
                           FROM dbo.Kasalar k LEFT JOIN dbo.MermerTurleri t ON t.TurID = k.TurID
                           WHERE k.Durum = N'Açık' ORDER BY k.KasaID DESC""")
        if kasalar.empty:
            st.info("Açık kasa yok. Soldan yeni kasa açın.")
        else:
            ks = st.selectbox("Hedef kasa", range(len(kasalar)),
                              format_func=lambda i: f"{kasalar.KasaKod[i]} · {kasalar.TurAdi[i]} · "
                                                    f"{kasalar.ToplamAlan_m2[i]:.1f}/{kasalar.Kapasite_m2[i]:.0f} m²")
            k = kasalar.iloc[ks]
            st.progress(min(k.ToplamAlan_m2 / k.Kapasite_m2, 1.0),
                        text=f"Doluluk %{100 * k.ToplamAlan_m2 / k.Kapasite_m2:.0f} · kalan {k.Kapasite_m2 - k.ToplamAlan_m2:.2f} m²")
            tum = st.checkbox("Uyumsuz plakaları da listele (iş kuralı testini göstermek için)")
            filtre = "" if tum or pd.isna(k.TurID) else f"AND b.TurID = {int(k.TurID)}"
            plakalar = sorgu(f"""SELECT TOP 300 p.PlakaID, p.PlakaKod, t.TurAdi, p.Alan_m2, p.YuzeyIslemi, p.KaliteSinifi
                                 FROM dbo.Plakalar p JOIN dbo.Bloklar b ON b.BlokID = p.BlokID
                                 JOIN dbo.MermerTurleri t ON t.TurID = b.TurID
                                 WHERE p.Durum = N'Stokta' {filtre} ORDER BY p.PlakaID""")
            if plakalar.empty:
                st.info("Bu kasaya uygun stokta plaka yok.")
            else:
                ps = st.selectbox("Plaka", range(len(plakalar)),
                                  format_func=lambda i: f"{plakalar.PlakaKod[i]} · {plakalar.TurAdi[i]} · "
                                                        f"{plakalar.Alan_m2[i]:.2f} m² · {plakalar.YuzeyIslemi[i]} {plakalar.KaliteSinifi[i]}")
                if st.button("📦 Kasala", type="primary"):
                    p = plakalar.iloc[ps]
                    calistir("sp_PlakaKasala", f"{p.PlakaKod} → {k.KasaKod}", "📦",
                             PlakaID=int(p.PlakaID), KasaID=int(k.KasaID))

    st.divider()
    st.subheader("Kasalar (vw_KasaListesi)")
    durum = st.segmented_control("Durum", ["Açık", "Kapalı", "Sevk Edildi"], default="Kapalı") \
        if hasattr(st, "segmented_control") else st.radio("Durum", ["Açık", "Kapalı", "Sevk Edildi"], horizontal=True)
    tablo(sorgu("""SELECT KasaKod, TurAdi AS Tür, OlusturmaTarihi AS Tarih, ToplamPlakaSayisi AS Plaka,
                          ToplamAlan_m2 AS [m²], Doluluk_Yuzde AS [Doluluk (yüzde)], Musteri AS Müşteri, SevkTarihi
                   FROM dbo.vw_KasaListesi WHERE Durum = %s ORDER BY KasaID DESC""", (durum or "Kapalı",)))

# =====================================================================
# 4. SİPARİŞ VE SEVKİYAT
# =====================================================================
elif secim == "🚚 Sipariş ve Sevkiyat":
    st.title("🚚 Sipariş ve Sevkiyat")
    t1, t2, t3 = st.tabs(["Sipariş takibi", "Yeni sipariş", "Sevkiyat oluştur"])
    with t1:
        df = sorgu("SELECT * FROM dbo.vw_SiparisTakip ORDER BY SiparisID DESC")
        tablo(df, column_config={"SiparisTutari_TL": st.column_config.NumberColumn("Tutar ₺", format="%.0f")})
        bekleyen = df[df.Durum == "Bekliyor"] if not df.empty else df
        if not bekleyen.empty:
            c1, c2 = st.columns([3, 1])
            iptal = c1.selectbox("İptal edilecek sipariş", bekleyen["SiparisID"],
                                 format_func=lambda s: f"#{s} · {bekleyen.loc[bekleyen.SiparisID == s, 'FirmaAdi'].iloc[0]}")
            if c2.button("İptal et", use_container_width=True):
                calistir("sp_SiparisIptal", f"Sipariş #{iptal} iptal edildi", "🗑️", SiparisID=int(iptal))
    with t2:
        mus = sorgu("SELECT MusteriID, FirmaAdi FROM dbo.Musteriler ORDER BY FirmaAdi")
        with st.form("siparis"):
            c1, c2 = st.columns(2)
            m = c1.selectbox("Müşteri", mus["FirmaAdi"])
            tur = c1.selectbox("Mermer türü", list(TUR_ID))
            talep = c2.number_input("Talep (m²)", 1.0, 5000.0, 150.0)
            liste = float(TURLER.loc[TURLER.TurAdi == tur, "SatisFiyati_m2"].iloc[0])
            fiyat = c2.number_input("Birim fiyat (₺/m²)", 1.0, value=liste)
            if st.form_submit_button("Siparişi kaydet"):
                calistir("sp_SiparisOlustur", lambda d: f"Sipariş #{int(d.iloc[0]['SiparisID'])} oluşturuldu", "🧾",
                         MusteriID=int(mus.loc[mus.FirmaAdi == m, "MusteriID"].iloc[0]),
                         TurID=TUR_ID[tur], Talep_m2=talep, BirimFiyat_m2=fiyat)
    with t3:
        acik = sorgu("""SELECT SiparisID, FirmaAdi, TurAdi, Kalan_m2 FROM dbo.vw_SiparisTakip
                        WHERE Durum IN (N'Bekliyor', N'Kısmi Sevk') ORDER BY SiparisID""")
        if acik.empty:
            st.info("Açık sipariş yok.")
        else:
            si = st.selectbox("Sipariş", range(len(acik)),
                              format_func=lambda i: f"#{acik.SiparisID[i]} · {acik.FirmaAdi[i]} · {acik.TurAdi[i]} · kalan {acik.Kalan_m2[i]:.0f} m²")
            s = acik.iloc[si]
            tum = st.checkbox("Tüm kapalı kasaları göster (tür uyuşmazlığı testini göstermek için)")
            kosul = "" if tum else "AND t.TurAdi = %s"
            kasalar = sorgu(f"""SELECT k.KasaID, k.KasaKod, t.TurAdi, k.ToplamAlan_m2
                                FROM dbo.Kasalar k JOIN dbo.MermerTurleri t ON t.TurID = k.TurID
                                WHERE k.Durum = N'Kapalı' {kosul} ORDER BY k.KasaID""",
                            None if tum else (s.TurAdi,))
            if kasalar.empty:
                st.warning("Bu türde sevke hazır (kapalı) kasa yok.")
            else:
                secilen = st.multiselect("Kasalar", kasalar["KasaID"],
                                         format_func=lambda i: "{} · {} · {:.1f} m²".format(
                                             *kasalar.loc[kasalar.KasaID == i, ["KasaKod", "TurAdi", "ToplamAlan_m2"]].iloc[0]))
                toplam = kasalar.loc[kasalar.KasaID.isin(secilen), "ToplamAlan_m2"].sum()
                arac = st.text_input("Araç plakası", "23 ABC 101")
                st.info(f"Seçilen: **{len(secilen)} kasa, {toplam:.1f} m²** · sipariş kalanı {s.Kalan_m2:.1f} m²")
                if st.button("🚚 Sevkiyatı oluştur", type="primary", disabled=not secilen):
                    calistir("sp_SevkiyatOlustur",
                             lambda d: f"Sevkiyat #{int(d.iloc[0]['SevkiyatID'])}: {int(d.iloc[0]['KasaSayisi'])} kasa", "🚚",
                             SiparisID=int(s.SiparisID), AracPlaka=arac,
                             KasaListesi=",".join(str(int(x)) for x in secilen))

# =====================================================================
# 5. RAPORLAR
# =====================================================================
elif secim == "📈 Raporlar":
    st.title("📈 Raporlar")
    t1, t2, t3 = st.tabs(["Aylık üretim (PIVOT)", "Müşteri analizi (window)", "Dönem özeti (TVF)"])
    with t1:
        yil = st.number_input("Yıl", 2020, 2100, date.today().year)
        _, df, _ = yordam("sp_AylikUretimRaporu", Yil=int(yil))
        tablo(df.round(1))
        st.caption("Kaynak: `EXEC sp_AylikUretimRaporu @Yil` — PIVOT ile tür × ay matrisi (m²).")
    with t2:
        _, df, _ = yordam("sp_MusteriAnalizi")
        if not df.empty:
            st.altair_chart(alt.Chart(df).mark_bar(color="#6A1128").encode(
                x=alt.X("Ciro_TL:Q", title="Ciro (₺)"), y=alt.Y("FirmaAdi:N", sort="-x", title=None),
                tooltip=["Sira", "FirmaAdi", "Ulke", alt.Tooltip("Ciro_TL:Q", format=",.0f"), "CiroPayi_Yuzde"]
            ).properties(height=280), use_container_width=True)
        tablo(df)
        st.caption("RANK() OVER, SUM() OVER () ve kümülatif SUM() OVER (ORDER BY … ROWS UNBOUNDED PRECEDING).")
    with t3:
        c1, c2 = st.columns(2)
        bas = c1.date_input("Başlangıç", date(date.today().year, 7, 1))
        bit = c2.date_input("Bitiş", date.today())
        tablo(sorgu("SELECT * FROM dbo.fn_DonemUretimOzeti(%s, %s) ORDER BY Uretim_m2 DESC", (bas, bit)))

# =====================================================================
# 6. VERİTABANI VE LOG
# =====================================================================
elif secim == "🗄️ Veritabanı ve Log":
    st.title("🗄️ Veritabanı Nesneleri ve İşlem Günlüğü")
    nes = sorgu("""SELECT o.type_desc AS Tür, o.name AS Ad, o.create_date AS Oluşturma
                   FROM sys.objects o WHERE o.is_ms_shipped = 0
                   AND o.type IN ('U','V','P','FN','IF','TF','TR','SO') ORDER BY o.type_desc, o.name""")
    if not nes.empty:
        ozet = nes.groupby("Tür").size().reset_index(name="Adet")
        c = st.columns(len(ozet))
        for i, r in ozet.iterrows():
            c[i].metric(r["Tür"].replace("SQL_", "").replace("_", " ").title(), r["Adet"])
        with st.expander("Tüm nesneler (sys.objects)"):
            tablo(nes)
    st.subheader("İşlem günlüğü (trigger ve yordamların yazdığı IslemLog)")
    c1, c2 = st.columns([1, 3])
    tablolar = ["Tümü"] + sorgu("SELECT DISTINCT Tablo FROM dbo.IslemLog ORDER BY Tablo")["Tablo"].tolist()
    t = c1.selectbox("Tablo", tablolar)
    if t == "Tümü":
        tablo(sorgu("SELECT TOP 200 Tarih, Tablo, IslemTipi, KayitID, Aciklama, Kullanici FROM dbo.IslemLog ORDER BY LogID DESC"))
    else:
        tablo(sorgu("SELECT TOP 200 Tarih, Tablo, IslemTipi, KayitID, Aciklama, Kullanici FROM dbo.IslemLog "
                    "WHERE Tablo = %s ORDER BY LogID DESC", (t,)))
