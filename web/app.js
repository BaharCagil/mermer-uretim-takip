/* ==========================================================
   Mermer ERP — tek sayfa arayüz (bağımlılıksız JS + Chart.js)
   Tüm veri /api uçlarından gelir; iş kuralları SQL Server'dadır.
   ========================================================== */
"use strict";

// ---------------------------------------------------------- yardımcılar
const $ = (s, k = document) => k.querySelector(s);
const $$ = (s, k = document) => [...k.querySelectorAll(s)];
const esc = v => String(v ?? "").replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
const sayi = (v, b = 0) => v == null || isNaN(v) ? "—" : Number(v).toLocaleString("tr-TR", { minimumFractionDigits: b, maximumFractionDigits: b });
const tl = v => v == null ? "—" : Number(v).toLocaleString("tr-TR", { maximumFractionDigits: 0 }) + " ₺";
const kisaTl = v => v >= 1e6 ? sayi(v / 1e6, 2) + " mn ₺" : v >= 1e3 ? sayi(v / 1e3, 0) + " bin ₺" : tl(v);
const tarih = v => v ? new Date(v).toLocaleDateString("tr-TR", { day: "2-digit", month: "short", year: "numeric" }) : "—";
const saat = v => v ? new Date(v).toLocaleString("tr-TR", { day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" }) : "";
const AYLAR = ["Oca", "Şub", "Mar", "Nis", "May", "Haz", "Tem", "Ağu", "Eyl", "Eki", "Kas", "Ara"];

let BEN = null, TANIM = { turler: [], ocaklar: [], musteriler: [] }, GRAFIKLER = [];
const turRenk = ad => (TANIM.turler.find(t => t.TurAdi === ad) || {}).RenkKodu || "#8C7A76";
const turEtiket = (ad, renk) => `<span class="tur"><i style="background:${esc(renk || turRenk(ad))}"></i>${esc(ad || "—")}</span>`;

const IKON = {
  panel: '<path d="M3 13h8V3H3zM13 21h8V11h-8zM3 21h8v-6H3zM13 3v6h8V3z"/>',
  blok: '<path d="M12 2 3 7v10l9 5 9-5V7z"/><path d="m3 7 9 5 9-5M12 12v10"/>',
  kesim: '<path d="M4 4h16v4H4zM4 10h16v4H4zM4 16h16v4H4z"/>',
  kasa: '<path d="M3 7h18v13H3zM3 7l3-4h12l3 4M9 11h6"/>',
  sevk: '<path d="M1 7h13v10H1zM14 10h4l3 3v4h-7"/><circle cx="5.5" cy="18.5" r="1.8"/><circle cx="17.5" cy="18.5" r="1.8"/>',
  rapor: '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
  sistem: '<ellipse cx="12" cy="5" rx="8" ry="3"/><path d="M4 5v6c0 1.7 3.6 3 8 3s8-1.3 8-3V5M4 11v6c0 1.7 3.6 3 8 3s8-1.3 8-3v-6"/>',
  arti: '<path d="M12 5v14M5 12h14"/>',
  kilit: '<rect x="4" y="11" width="16" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/>',
  m2: '<path d="M3 3h18v18H3zM3 9h18M9 3v18"/>',
  para: '<path d="M12 2v20M17 6H9.5a3.5 3.5 0 0 0 0 7h5a3.5 3.5 0 0 1 0 7H6"/>',
  fire: '<path d="M12 2s5 5 5 10a5 5 0 0 1-10 0c0-2 1-3.5 2-4.5 0 2 1 3 2 3 0-3 1-6 1-8.5z"/>',
  siparis: '<path d="M6 2h12v20l-3-2-3 2-3-2-3 2zM9 7h6M9 11h6M9 15h4"/>',
};
const ikon = ad => `<svg viewBox="0 0 24 24">${IKON[ad]}</svg>`;

// ---------------------------------------------------------- API
async function api(yol, govde, yontem) {
  const r = await fetch("/api" + yol, {
    method: yontem || (govde ? "POST" : "GET"),
    headers: govde ? { "Content-Type": "application/json" } : {},
    body: govde ? JSON.stringify(govde) : undefined,
    credentials: "same-origin",
  });
  if (r.status === 401 && yol !== "/giris") { girisGoster(); throw new Error("Oturum süresi doldu."); }
  const veri = await r.json().catch(() => ({}));
  if (!r.ok) {
    let m = veri.hata || "İşlem tamamlanamadı.";
    if (Array.isArray(veri.detail)) m = "Form alanlarını kontrol edin: " + veri.detail.map(d => d.loc.at(-1)).join(", ");
    throw new Error(m);
  }
  return veri;
}

// ---------------------------------------------------------- bildirim
function bildir(metin, tur = "basari", baslik) {
  const kod = (metin.match(/^\[(\d+)\]\s*/) || [])[1];
  const temiz = metin.replace(/^\[\d+\]\s*/, "");
  const el = document.createElement("div");
  el.className = "bildirim " + tur;
  el.innerHTML = `<span class="b-ikon">${tur === "hata" ? "!" : "✓"}</span><div><b>${esc(baslik || (tur === "hata" ? "Veritabanı işlemi reddetti" : "İşlem tamamlandı"))}</b>${esc(temiz)}${kod ? `<br><span class="kod">THROW ${kod}</span>` : ""}</div>`;
  $("#bildirimler").append(el);
  setTimeout(() => { el.style.transition = "opacity .3s"; el.style.opacity = 0; setTimeout(() => el.remove(), 300); }, tur === "hata" ? 7000 : 4000);
}
async function islem(fn, basariMetni) {
  try { const s = await fn(); if (basariMetni) bildir(typeof basariMetni === "function" ? basariMetni(s) : basariMetni); return s; }
  catch (e) { bildir(e.message, "hata"); throw e; }
}

// ---------------------------------------------------------- modal
function modal(html, bagla) {
  $("#modalKutu").innerHTML = html;
  $("#modal").hidden = false;
  $$("[data-kapat]", $("#modal")).forEach(b => b.onclick = modalKapat);
  bagla && bagla($("#modalKutu"));
}
function modalKapat() { $("#modal").hidden = true; }

// ---------------------------------------------------------- grafik
function grafik(tuval, ayar) {
  Chart.defaults.font.family = "Inter, system-ui, sans-serif";
  Chart.defaults.font.size = 12;
  Chart.defaults.color = "#7D6B68";
  const g = new Chart(tuval, ayar);
  GRAFIKLER.push(g);
  return g;
}
const eksen = (ekstra = {}) => ({ grid: { color: "#F0E8E3" }, border: { display: false }, ...ekstra });

// ---------------------------------------------------------- menü ve yönlendirme
const SAYFALAR = [
  { id: "panel", ad: "Yönetici Paneli", ust: "Genel bakış", ikon: "panel", yonetici: true, grup: "İzleme" },
  { id: "bloklar", ad: "Blok Kabul", ust: "Üretim", ikon: "blok", grup: "Üretim" },
  { id: "kesim", ad: "Plaka Kesim", ust: "Üretim", ikon: "kesim" },
  { id: "kasalama", ad: "Kasalama", ust: "Paketleme", ikon: "kasa" },
  { id: "siparis", ad: "Sipariş ve Sevkiyat", ust: "Satış", ikon: "sevk", yonetici: true, grup: "Satış ve analiz" },
  { id: "raporlar", ad: "Raporlar", ust: "Analiz", ikon: "rapor", yonetici: true },
  { id: "sistem", ad: "Veritabanı ve Log", ust: "Sistem", ikon: "sistem", yonetici: true },
];
const izinli = () => SAYFALAR.filter(s => !s.yonetici || BEN.yetki === "Yönetici");

function menuCiz() {
  $("#menu").innerHTML = izinli().map(s =>
    `${s.grup ? `<div class="grup">${s.grup}</div>` : ""}<a href="#${s.id}" data-id="${s.id}">${ikon(s.ikon)}<span>${s.ad}</span></a>`).join("");
}

async function yonlendir() {
  const sayfalar = izinli();
  const id = location.hash.slice(1).split("/")[0];
  const s = sayfalar.find(x => x.id === id) || sayfalar[0];
  if (s.id !== id) { location.hash = s.id; return; }
  $$("#menu a").forEach(a => a.classList.toggle("aktif", a.dataset.id === s.id));
  $("#sayfaBaslik").textContent = s.ad;
  $("#sayfaUst").textContent = s.ust;
  GRAFIKLER.forEach(g => g.destroy()); GRAFIKLER = [];
  const ic = $("#icerik");
  ic.style.animation = "none"; ic.offsetHeight; ic.style.animation = "";
  ic.innerHTML = `<div class="kart bos">Yükleniyor…</div>`;
  try { await CIZ[s.id](ic, location.hash.split("/")[1]); }
  catch (e) { ic.innerHTML = `<div class="kart bos">${esc(e.message)}</div>`; }
}

// ---------------------------------------------------------- tablo üretici
function tablo(sutunlar, satirlar, { bos = "Kayıt yok.", tikla, secili } = {}) {
  if (!satirlar.length) return `<div class="tablo-sar"><div class="bos">${bos}</div></div>`;
  return `<div class="tablo-sar"><table><thead><tr>${sutunlar.map(s => `<th class="${s.sayi ? "sayi" : ""}">${s.ad}</th>`).join("")}</tr></thead><tbody>${
    satirlar.map((r, i) => `<tr class="${tikla ? "tiklanir" : ""} ${secili && secili(r) ? "secili" : ""}" data-i="${i}">${
      sutunlar.map(s => `<td class="${s.sayi ? "sayi" : ""}">${s.f ? s.f(r) : esc(r[s.k])}</td>`).join("")}</tr>`).join("")
  }</tbody></table></div>`;
}
const durumRozet = d => {
  const r = { "Stokta": "mavi", "Kasalandı": "visne", "Sevk Edildi": "yesil", "Açık": "mavi", "Kapalı": "sari", "Ham": "gri", "Kesildi": "yesil",
    "Bekliyor": "sari", "Kısmi Sevk": "mavi", "Tamamlandı": "yesil", "İptal": "kirmizi" }[d] || "gri";
  return `<span class="rozet r-${r}">${esc(d)}</span>`;
};
const fireRozet = f => f == null ? '<span class="soluk">—</span>' : `<span class="rozet ${f < 32 ? "r-yesil" : f < 38 ? "r-sari" : "r-kirmizi"}">%${sayi(f, 1)}</span>`;
const barHtml = (oran, cls = "") => `<div class="bar-satir"><div class="bar ${cls}"><span style="width:${Math.min(100, Math.max(0, oran))}%"></span></div><small>%${sayi(oran, 0)}</small></div>`;

// ==========================================================================
//  SAYFALAR
// ==========================================================================
const CIZ = {};

// ---------------------------------------------------------- PANEL
CIZ.panel = async ic => {
  const p = await api("/pano");
  const o = p.ozet;
  const kpi = (baslik, deger, alt, ik, vurgu, birim = "") =>
    `<div class="kart kpi ${vurgu ? "vurgu" : ""}"><div class="k-ust">${baslik}<span class="k-ikon">${ikon(ik)}</span></div>
     <div class="k-deger">${deger}${birim ? `<small>${birim}</small>` : ""}</div><div class="k-alt">${alt}</div></div>`;
  ic.innerHTML = `
  <div class="izgara i4">
    ${kpi("Satılabilir stok", sayi(o.SatilabilirStok_m2), `${sayi(o.StoktakiPlaka)} plaka kasalanmayı bekliyor`, "m2", true, "m²")}
    ${kpi("Stok değeri", kisaTl(o.StokDegeri_TL), "Kalite katsayılı tahmini değer", "para")}
    ${kpi("Ortalama fire", "%" + sayi(o.OrtalamaFire, 1), "Kesilen bloklarda hacim kaybı", "fire")}
    ${kpi("Sevk edilen ciro", kisaTl(o.SevkEdilenCiro_TL), `${sayi(o.SevkeHazirKasa)} kasa sevke hazır · ${sayi(o.AcikSiparis)} açık sipariş`, "siparis")}
  </div>
  <div class="izgara i-3-2">
    <div class="kart"><div class="kart-bas"><div><h3>Aylık üretim</h3><p>Kesilen plakaların alanı, mermer türüne göre (m²)</p></div></div><div class="grafik"><canvas id="gAylik"></canvas></div></div>
    <div class="kart"><div class="kart-bas"><div><h3>Türe göre fire oranı</h3><p>Düşük olan daha verimli</p></div></div><div class="grafik"><canvas id="gFire"></canvas></div></div>
  </div>
  <div class="izgara i-2-3">
    <div class="kart"><div class="kart-bas"><div><h3>Satılabilir stok</h3><p>Stokta ve kasalanmış plakalar (m²)</p></div></div><div class="grafik kisa"><canvas id="gStok"></canvas></div></div>
    <div class="kart"><div class="kart-bas"><div><h3>Açık siparişler</h3><p>Talep edilen alanın ne kadarı sevk edildi</p></div><a class="btn btn-ikincil btn-kucuk" href="#siparis">Tümü</a></div>
      ${tablo([
        { ad: "Müşteri", f: r => `<b>${esc(r.FirmaAdi)}</b><br><small class="soluk">${esc(r.Ulke)}</small>` },
        { ad: "Tür", f: r => turEtiket(r.TurAdi) },
        { ad: "İlerleme", f: r => `<div style="min-width:130px">${barHtml(100 * r.SevkEdilen_m2 / r.Talep_m2, "yesil")}<small class="soluk">kalan ${sayi(r.Kalan_m2)} m²</small></div>` },
        { ad: "Durum", f: r => durumRozet(r.Durum) },
      ], p.siparisler, { bos: "Açık sipariş yok." })}
    </div>
  </div>
  <div class="kart"><div class="kart-bas"><div><h3>Son işlemler</h3><p>Tetikleyici ve yordamların IslemLog tablosuna yazdığı kayıtlar</p></div><a class="btn btn-ikincil btn-kucuk" href="#sistem">Günlüğün tamamı</a></div>
    <div class="log">${p.sonIslemler.map(logSatir).join("")}</div></div>`;

  // aylık üretim — yığılmış sütun
  const aylar = [...new Set(p.aylik.map(r => r.Ay))];
  const turler = [...new Set(p.aylik.map(r => r.TurAdi))];
  grafik($("#gAylik"), {
    type: "bar",
    data: { labels: aylar.map(a => AYLAR[+a.slice(5) - 1] + " " + a.slice(2, 4)),
      datasets: turler.map(t => ({ label: t, backgroundColor: turRenk(t), borderRadius: 4, borderSkipped: false, maxBarThickness: 46,
        data: aylar.map(a => (p.aylik.find(r => r.Ay === a && r.TurAdi === t) || {}).m2 || 0) })) },
    options: { maintainAspectRatio: false, plugins: { legend: { position: "bottom", labels: { usePointStyle: true, boxWidth: 8 } },
      tooltip: { callbacks: { label: c => ` ${c.dataset.label}: ${sayi(c.raw)} m²` } } },
      scales: { x: { stacked: true, grid: { display: false } }, y: eksen({ stacked: true, ticks: { callback: v => sayi(v) } }) } },
  });
  grafik($("#gFire"), {
    type: "bar",
    data: { labels: p.fire.map(r => r.TurAdi), datasets: [{ data: p.fire.map(r => r.Fire), backgroundColor: p.fire.map(r => turRenk(r.TurAdi)), borderRadius: 6, maxBarThickness: 26 }] },
    options: { indexAxis: "y", maintainAspectRatio: false, plugins: { legend: { display: false }, tooltip: { callbacks: { label: c => ` Fire: %${sayi(c.raw, 1)}` } } },
      scales: { x: eksen({ min: 0, ticks: { callback: v => "%" + v } }), y: { grid: { display: false } } } },
  });
  const stokTur = [...new Set(p.stok.map(r => r.TurAdi))];
  grafik($("#gStok"), {
    type: "bar",
    data: { labels: stokTur, datasets: ["Stokta", "Kasalandı"].map((d, i) => ({ label: d, backgroundColor: i ? "#6A1128" : "#D9B3BC", borderRadius: 4, maxBarThickness: 22,
      data: stokTur.map(t => (p.stok.find(r => r.TurAdi === t && r.Durum === d) || {}).m2 || 0) })) },
    options: { indexAxis: "y", maintainAspectRatio: false, plugins: { legend: { position: "bottom", labels: { usePointStyle: true, boxWidth: 8 } } },
      scales: { x: eksen({ stacked: true, ticks: { callback: v => sayi(v) } }), y: { stacked: true, grid: { display: false } } } },
  });
};

const logSatir = r => `<div class="log-oge"><time>${saat(r.Tarih)}</time><span>${durumRozetLog(r)}</span><span>${esc(r.Aciklama)}</span><span class="kim">${esc(r.Kullanici)}</span></div>`;
const durumRozetLog = r => {
  const t = r.IslemTipi;
  const c = /Silme|İptal/.test(t) ? "kirmizi" : /Kapatma/.test(t) ? "sari" : /Giriş/.test(t) ? "mavi" : /Ekleme|Kesim/.test(t) ? "yesil" : "visne";
  return `<span class="rozet r-${c}">${esc(r.Tablo)} · ${esc(t)}</span>`;
};

// ---------------------------------------------------------- BLOK KABUL
CIZ.bloklar = async ic => {
  const bloklar = await api("/bloklar");
  const bugun = new Date().toISOString().slice(0, 10);
  ic.innerHTML = `
  <div class="izgara i-1-2">
    <div class="kart" style="align-self:start">
      <div class="kart-bas"><div><h3>Yeni blok kabulü</h3><p><code>sp_BlokKabul</code> ile kaydedilir</p></div></div>
      <form id="blokForm" class="form-izgara">
        <label class="alan tam">Blok kodu<input name="BlokKod" required value="BLK-${new Date().getFullYear() % 100}-"></label>
        <label class="alan">Mermer türü<select name="TurID">${TANIM.turler.map(t => `<option value="${t.TurID}">${esc(t.TurAdi)}</option>`).join("")}</select></label>
        <label class="alan">Ocak<select name="OcakID">${TANIM.ocaklar.map(t => `<option value="${t.OcakID}">${esc(t.OcakAdi)} · ${esc(t.Il)}</option>`).join("")}</select></label>
        <label class="alan">En (cm)<input name="En_cm" type="number" min="50" max="400" value="160" required></label>
        <label class="alan">Boy (cm)<input name="Boy_cm" type="number" min="50" max="400" value="290" required></label>
        <label class="alan">Yükseklik (cm)<input name="Yukseklik_cm" type="number" min="50" max="300" value="150" required></label>
        <label class="alan">Geliş tarihi<input name="GelisTarihi" type="date" value="${bugun}"></label>
        <label class="alan">Alış fiyatı (₺)<input name="AlisFiyati" type="number" min="0" step="100" value="120000" required></label>
        <label class="alan">Ağırlık (ton) <small>boşsa hesaplanır</small><input name="Agirlik_Ton" type="number" step="0.01" placeholder="otomatik"></label>
        <div class="onizleme tam" id="blokOnizleme"></div>
        <button class="btn btn-ana tam" type="submit">${ikon("arti")} Bloğu kaydet</button>
      </form>
    </div>
    <div class="kart">
      <div class="kart-bas"><div><h3>Bloklar ve verimlilik</h3><p><code>vw_UretimVerimlilikRaporu</code> · ${bloklar.length} blok · satıra tıklayınca kesim ekranı açılır</p></div>
        <input class="ara" id="blokAra" placeholder="Kod, tür veya ocak ara…"></div>
      <div id="blokTablo"></div>
    </div>
  </div>`;
  const f = $("#blokForm");
  const onizle = () => {
    const d = Object.fromEntries(new FormData(f));
    const t = TANIM.turler.find(x => x.TurID == d.TurID);
    const hacim = d.En_cm * d.Boy_cm * d.Yukseklik_cm / 1e6;
    $("#blokOnizleme").innerHTML = `<span>Hacim <b>${sayi(hacim, 3)} m³</b></span><span>Tahmini ağırlık <b>${sayi(hacim * 2.7, 1)} t</b></span><span>Tür ${turEtiket(t?.TurAdi, t?.RenkKodu)}</span>`;
  };
  f.oninput = onizle; onizle();
  f.onsubmit = async e => {
    e.preventDefault();
    const d = Object.fromEntries(new FormData(f));
    ["TurID", "OcakID", "En_cm", "Boy_cm", "Yukseklik_cm", "AlisFiyati"].forEach(k => d[k] = Number(d[k]));
    d.Agirlik_Ton = d.Agirlik_Ton ? Number(d.Agirlik_Ton) : null;
    d.GelisTarihi = d.GelisTarihi || null;
    await islem(() => api("/bloklar", d), s => `${d.BlokKod} kaydedildi · ${sayi(s.Agirlik_Ton, 2)} ton`);
    yonlendir();
  };
  const ciz = (q = "") => {
    const l = bloklar.filter(b => (b.BlokKod + b.TurAdi + b.OcakAdi).toLocaleLowerCase("tr").includes(q.toLocaleLowerCase("tr")));
    $("#blokTablo").innerHTML = tablo([
      { ad: "Blok", f: r => `<b>${esc(r.BlokKod)}</b><br><small class="soluk">${esc(r.OcakAdi)}</small>` },
      { ad: "Tür", f: r => turEtiket(r.TurAdi) },
      { ad: "Geliş", f: r => tarih(r.GelisTarihi) },
      { ad: "Hacim", sayi: true, f: r => sayi(r.Hacim_m3, 2) + " m³" },
      { ad: "Plaka", sayi: true, f: r => sayi(r.PlakaSayisi) },
      { ad: "Üretim", sayi: true, f: r => sayi(r.Uretilen_m2, 1) + " m²" },
      { ad: "Fire", f: r => fireRozet(r.FireOrani_Yuzde) },
      { ad: "Durum", f: r => durumRozet(r.Durum) },
    ], l, { tikla: true });
    $$("#blokTablo tbody tr").forEach(tr => tr.onclick = () => location.hash = "kesim/" + l[tr.dataset.i].BlokID);
  };
  $("#blokAra").oninput = e => ciz(e.target.value); ciz();
};

// ---------------------------------------------------------- PLAKA KESİM
CIZ.kesim = async (ic, seciliId) => {
  const bloklar = await api("/bloklar");
  if (!bloklar.length) { ic.innerHTML = `<div class="kart bos">Kayıtlı blok yok.</div>`; return; }
  const sirali = [...bloklar].sort((a, b) => (a.Durum === "Ham" ? -1 : 0) - (b.Durum === "Ham" ? -1 : 0));
  const sec = +seciliId || sirali[0].BlokID;
  const b = await api("/bloklar/" + sec);
  const kullanilabilir = b.Hacim_m3 * 0.95 - b.Kullanilan_m3;
  ic.innerHTML = `
  <div class="izgara" style="grid-template-columns:300px minmax(0,1fr)">
    <div class="kart" style="align-self:start">
      <div class="kart-bas"><div><h3>Bloklar</h3><p>Önce kesilmemiş olanlar</p></div></div>
      <div class="blok-liste">${sirali.map(x => `<button class="blok-oge ${x.BlokID === sec ? "secili" : ""}" data-id="${x.BlokID}">
        <div><b>${esc(x.BlokKod)}</b><small>${turEtiket(x.TurAdi)} · ${sayi(x.PlakaSayisi)} plaka</small></div>${durumRozet(x.Durum)}</button>`).join("")}</div>
    </div>
    <div class="izgara" style="align-content:start">
      <div class="kart">
        <div class="kart-bas"><div><h3>${esc(b.BlokKod)}</h3><p>${esc(b.OcakAdi)} · ${tarih(b.GelisTarihi)} tarihinde kabul edildi</p></div>${turEtiket(b.TurAdi, b.RenkKodu)}</div>
        <div class="blok-ozet">
          <div><small>Ölçü (cm)</small><b>${sayi(b.En_cm)}×${sayi(b.Boy_cm)}×${sayi(b.Yukseklik_cm)}</b></div>
          <div><small>Hacim</small><b>${sayi(b.Hacim_m3, 2)} m³</b></div>
          <div><small>Ağırlık</small><b>${sayi(b.Agirlik_Ton, 1)} t</b></div>
          <div><small>Fire oranı</small><b>${b.FireOrani == null ? "—" : "%" + sayi(b.FireOrani, 1)}</b></div>
        </div>
        <div class="hacim"><div class="hacim-bar" id="hacimBar"></div>
          <div class="lejant"><span><i style="background:#6A1128"></i>Kesilmiş</span><span><i style="background:#D9A0AE"></i>Bu kesim</span><span><i style="background:#EFE6E1;box-shadow:inset 0 0 0 1px #DDD"></i>Kullanılabilir (%95 sınırı)</span></div></div>
        <form id="kesimForm" class="form-izgara" style="grid-template-columns:repeat(3,minmax(0,1fr))">
          <label class="alan">Adet<input name="Adet" type="number" min="1" max="200" value="10" required></label>
          <label class="alan">Plaka en (cm)<input name="En_cm" type="number" min="10" step="0.5" value="${b.Yukseklik_cm - 10}" required></label>
          <label class="alan">Plaka boy (cm)<input name="Boy_cm" type="number" min="10" step="0.5" value="${b.Boy_cm - 10}" required></label>
          <div class="alan">Kalınlık<div class="secim" data-ad="Kalinlik_cm">${[2, 3, 4, 5].map((k, i) => `<button type="button" data-v="${k}" class="${i ? "" : "aktif"}">${k} cm</button>`).join("")}</div></div>
          <div class="alan">Yüzey işlemi<div class="secim" data-ad="YuzeyIslemi">${["Cilalı", "Honlu", "Eskitme", "Ham"].map((k, i) => `<button type="button" data-v="${k}" class="${i ? "" : "aktif"}">${k}</button>`).join("")}</div></div>
          <div class="alan">Kalite<div class="secim" data-ad="KaliteSinifi">${["A", "B", "C"].map((k, i) => `<button type="button" data-v="${k}" class="${i ? "" : "aktif"}">${k}</button>`).join("")}</div></div>
          <div class="onizleme" id="kesimOnizleme" style="grid-column:1/-1"></div>
          <div style="grid-column:1/-1;display:flex;justify-content:flex-end"><button class="btn btn-ana" type="submit">Kesimi kaydet</button></div>
        </form>
      </div>
      <div class="kart"><div class="kart-bas"><div><h3>Bu bloğun plakaları</h3><p><code>fn_BlokPlakalari(${b.BlokID})</code> · ${b.plakalar.length} plaka</p></div></div>
        ${tablo([
          { ad: "Plaka", f: r => `<span class="mono">${esc(r.PlakaKod)}</span>` },
          { ad: "Kesim", f: r => tarih(r.KesimTarihi) },
          { ad: "Ölçü", sayi: true, f: r => `${sayi(r.En_cm)}×${sayi(r.Boy_cm)}×${sayi(r.Kalinlik_cm)}` },
          { ad: "Alan", sayi: true, f: r => sayi(r.Alan_m2, 2) + " m²" },
          { ad: "Yüzey · kalite", f: r => `${esc(r.YuzeyIslemi)} · ${esc(r.KaliteSinifi)}` },
          { ad: "Durum", f: r => durumRozet(r.Durum) }, { ad: "Kasa", f: r => esc(r.KasaKod || "—") },
        ], b.plakalar, { bos: "Bu bloktan henüz plaka kesilmedi." })}
      </div>
    </div>
  </div>`;
  $$(".blok-oge").forEach(x => x.onclick = () => location.hash = "kesim/" + x.dataset.id);
  const f = $("#kesimForm");
  const secimler = {};
  $$(".secim", f).forEach(g => {
    secimler[g.dataset.ad] = g.querySelector(".aktif").dataset.v;
    g.onclick = e => { const bt = e.target.closest("button"); if (!bt) return; $$("button", g).forEach(x => x.classList.remove("aktif")); bt.classList.add("aktif"); secimler[g.dataset.ad] = bt.dataset.v; onizle(); };
  });
  const onizle = () => {
    const d = Object.fromEntries(new FormData(f));
    const alan = d.Adet * d.En_cm * d.Boy_cm / 1e4, hacim = alan * secimler.Kalinlik_cm / 100;
    const yeniFire = 100 * (1 - (b.Kullanilan_m3 + hacim) / b.Hacim_m3);
    const asim = hacim > kullanilabilir;
    $("#hacimBar").innerHTML = `<span style="width:${100 * b.Kullanilan_m3 / b.Hacim_m3}%;background:#6A1128"></span><span style="width:${Math.min(100 * hacim / b.Hacim_m3, 100)}%;background:${asim ? "#B42318" : "#D9A0AE"}"></span>`;
    $("#kesimOnizleme").innerHTML = `<span>Bu kesim <b>${sayi(alan, 2)} m²</b> · ${sayi(hacim, 3)} m³</span><span>Kalan kullanılabilir <b>${sayi(kullanilabilir, 3)} m³</b></span>
      <span>${asim ? `<b style="color:var(--kirmizi)">Blok hacmi yetmez — veritabanı reddedecek (50014)</b>` : `Kesimden sonra blok kullanımı <b>%${sayi(100 - yeniFire, 1)}</b>`}</span>`;
  };
  f.oninput = onizle; onizle();
  f.onsubmit = async e => {
    e.preventDefault();
    const d = Object.fromEntries(new FormData(f));
    const govde = { Adet: +d.Adet, En_cm: +d.En_cm, Boy_cm: +d.Boy_cm, Kalinlik_cm: +secimler.Kalinlik_cm, YuzeyIslemi: secimler.YuzeyIslemi, KaliteSinifi: secimler.KaliteSinifi };
    await islem(() => api(`/bloklar/${sec}/kes`, govde), s => `${s.KesilenAdet} plaka kesildi · fire %${sayi(s.GuncelFireOrani, 1)}`);
    yonlendir();
  };
};

// ---------------------------------------------------------- KASALAMA
CIZ.kasalama = async (ic, seciliId) => {
  const acik = await api("/kasalar?durum=" + encodeURIComponent("Açık"));
  const sec = acik.find(k => k.KasaID === +seciliId) || acik[0];
  let tumu = false;
  ic.innerHTML = `
  <div class="kart">
    <div class="kart-bas"><div><h3>Açık kasalar</h3><p>Bir kasa seçin, ardından plaka ekleyin. %90 dolunca <code>trg_KasaKapasiteKontrol</code> kasayı kendiliğinden kapatır.</p></div>
      <div style="display:flex;gap:8px">${sec && sec.ToplamPlakaSayisi > 0 ? `<button class="btn btn-ikincil" id="kapatBtn">${ikon("kilit")} Seçili kasayı kapat</button>` : ""}</div></div>
    <div class="kasa-izgara">
      ${acik.map(k => `<button class="kasa ${sec && k.KasaID === sec.KasaID ? "secili" : ""}" data-id="${k.KasaID}">
        <div class="ks-ust"><b>${esc(k.KasaKod)}</b>${k.TurAdi ? `<span class="tur"><i style="background:${esc(k.RenkKodu)}"></i></span>` : '<span class="rozet r-gri">boş</span>'}</div>
        <div class="kasa-gorsel"><span style="width:${k.Doluluk_Yuzde}%;--renk:${esc(k.RenkKodu || "#6A1128")}"></span></div>
        <div class="ks-m2"><span>${sayi(k.ToplamAlan_m2, 1)} / ${sayi(k.Kapasite_m2)} m²</span><span>${k.ToplamPlakaSayisi} plaka</span></div></button>`).join("")}
      <button class="kasa kasa-yeni" id="yeniKasa">${ikon("arti")}<span>Yeni kasa aç</span></button>
    </div>
  </div>
  <div class="izgara i-3-2">
    <div class="kart">
      <div class="kart-bas"><div><h3>Stoktaki plakalar</h3><p id="plakaAciklama"></p></div>
        <label class="anahtar"><input type="checkbox" id="tumuSec"> Uyumsuz türleri de göster</label></div>
      <div id="plakaTablo"></div>
    </div>
    <div class="kart" style="align-self:start">
      <div class="kart-bas"><div><h3>${sec ? esc(sec.KasaKod) : "Kasa seçilmedi"}</h3><p>${sec ? (sec.TurAdi ? esc(sec.TurAdi) : "Tür ilk plakayla belirlenir") : "Yeni bir kasa açın"}</p></div></div>
      ${sec ? `<div class="kasa-gorsel" style="height:80px"><span style="width:${sec.Doluluk_Yuzde}%;--renk:${esc(sec.RenkKodu || "#6A1128")}"></span></div>
      <div class="cubuk-alt"><span><b>${sayi(sec.ToplamAlan_m2, 2)}</b> / ${sayi(sec.Kapasite_m2)} m² · kalan <b>${sayi(sec.Kapasite_m2 - sec.ToplamAlan_m2, 2)} m²</b></span><span class="rozet r-mavi">%${sayi(sec.Doluluk_Yuzde, 0)} dolu</span></div>
      <div id="kasaIcerik" style="margin-top:16px"></div>` : ""}
    </div>
  </div>
  <div class="kart"><div class="kart-bas"><div><h3>Tüm kasalar</h3><p><code>vw_KasaListesi</code></p></div>
    <div class="sekmeler" id="kasaSekme">${["Kapalı", "Sevk Edildi", "Açık"].map((d, i) => `<button data-d="${d}" class="${i ? "" : "aktif"}">${d}</button>`).join("")}</div></div>
    <div id="kasaListe"></div></div>`;

  $$(".kasa[data-id]").forEach(k => k.onclick = () => location.hash = "kasalama/" + k.dataset.id);
  $("#yeniKasa").onclick = () => modal(`<h3>Yeni kasa aç</h3><p class="soluk">Kasa kodu <code>seq_KasaNo</code> sırasından üretilir.</p>
      <label class="alan" style="margin-top:16px">Kapasite (m²)<input id="kapIn" type="number" min="5" max="60" value="30"></label>
      <div class="modal-alt"><button class="btn btn-ikincil" data-kapat>Vazgeç</button><button class="btn btn-ana" id="kasaAcBtn">Kasayı aç</button></div>`,
    k => $("#kasaAcBtn", k).onclick = async () => {
      const s = await islem(() => api("/kasalar", { Kapasite_m2: +$("#kapIn").value }), s => `${s.KasaKod} açıldı`);
      modalKapat(); location.hash = "kasalama/" + s.KasaID;
    });
  if ($("#kapatBtn")) $("#kapatBtn").onclick = async () => { await islem(() => api(`/kasalar/${sec.KasaID}/kapat`, {}), `${sec.KasaKod} kapatıldı`); location.hash = "kasalama"; yonlendir(); };

  const plakaCiz = async () => {
    if (!sec) { $("#plakaTablo").innerHTML = `<div class="bos">Önce bir kasa açın.</div>`; return; }
    const filtre = !tumu && sec.TurID ? "?tur_id=" + sec.TurID : "";
    const plakalar = await api("/stok-plakalar" + filtre);
    $("#plakaAciklama").textContent = tumu ? "Tüm türler — farklı türü kasalamayı deneyin, veritabanı reddeder" : sec.TurID ? `Yalnızca ${sec.TurAdi} · ${plakalar.length} plaka` : `${plakalar.length} plaka`;
    $("#plakaTablo").innerHTML = tablo([
      { ad: "Plaka", f: r => `<span class="mono">${esc(r.PlakaKod)}</span>` },
      { ad: "Tür", f: r => turEtiket(r.TurAdi, r.RenkKodu) },
      { ad: "Alan", sayi: true, f: r => sayi(r.Alan_m2, 2) + " m²" },
      { ad: "Yüzey", f: r => `${esc(r.YuzeyIslemi)} · ${esc(r.KaliteSinifi)}` },
      { ad: "", f: r => `<button class="btn btn-ana btn-kucuk" data-p="${r.PlakaID}">Kasala</button>` },
    ], plakalar, { bos: "Bu türde stokta plaka yok." });
    $$("#plakaTablo [data-p]").forEach(bt => bt.onclick = async () => {
      bt.disabled = true;
      try {
        const s = await islem(() => api("/kasala", { PlakaID: +bt.dataset.p, KasaID: sec.KasaID }),
          s => s.Durum === "Kapalı" ? `Kasa %90'ı geçti ve tetikleyici tarafından kapatıldı (${sayi(s.ToplamAlan_m2, 1)} m²)` : `Plaka ${s.KasaKod} kasasına yerleştirildi`);
        location.hash = s.Durum === "Kapalı" ? "kasalama" : "kasalama/" + sec.KasaID; yonlendir();
      } catch { bt.disabled = false; }
    });
  };
  $("#tumuSec").onchange = e => { tumu = e.target.checked; plakaCiz(); };
  plakaCiz();
  if (sec) api(`/kasalar/${sec.KasaID}/plakalar`).then(l => {
    $("#kasaIcerik").innerHTML = l.length ? `<div class="etiketler">${l.map(p => `<code>${esc(p.PlakaKod)} · ${sayi(p.Alan_m2, 2)}</code>`).join("")}</div>` : `<p class="soluk" style="margin:0">Kasa boş.</p>`;
  });

  const listeCiz = async d => {
    const l = await api("/kasalar?durum=" + encodeURIComponent(d));
    $("#kasaListe").innerHTML = tablo([
      { ad: "Kasa", f: r => `<b>${esc(r.KasaKod)}</b>` }, { ad: "Tür", f: r => turEtiket(r.TurAdi, r.RenkKodu) },
      { ad: "Tarih", f: r => tarih(r.OlusturmaTarihi) }, { ad: "Plaka", sayi: true, k: "ToplamPlakaSayisi" },
      { ad: "Alan", sayi: true, f: r => sayi(r.ToplamAlan_m2, 1) + " m²" }, { ad: "Doluluk", f: r => barHtml(r.Doluluk_Yuzde) },
      { ad: "Müşteri", f: r => esc(r.Musteri || "—") }, { ad: "Durum", f: r => durumRozet(r.Durum) },
    ], l);
  };
  $("#kasaSekme").onclick = e => { const bt = e.target.closest("button"); if (!bt) return; $$("#kasaSekme button").forEach(x => x.classList.toggle("aktif", x === bt)); listeCiz(bt.dataset.d); };
  listeCiz("Kapalı");
};

// ---------------------------------------------------------- SİPARİŞ VE SEVKİYAT
CIZ.siparis = async (ic, seciliId) => {
  const sip = await api("/siparisler");
  const acik = sip.filter(s => ["Bekliyor", "Kısmi Sevk"].includes(s.Durum));
  const sec = acik.find(s => s.SiparisID === +seciliId) || acik[0];
  const toplamCiro = sip.filter(s => s.Durum !== "İptal").reduce((a, s) => a + s.SiparisTutari_TL, 0);
  ic.innerHTML = `
  <div class="izgara i4">
    <div class="kart kpi"><div class="k-ust">Toplam sipariş<span class="k-ikon">${ikon("siparis")}</span></div><div class="k-deger">${sip.length}</div><div class="k-alt">${acik.length} açık</div></div>
    <div class="kart kpi"><div class="k-ust">Sipariş tutarı<span class="k-ikon">${ikon("para")}</span></div><div class="k-deger">${kisaTl(toplamCiro)}</div><div class="k-alt">İptaller hariç</div></div>
    <div class="kart kpi"><div class="k-ust">Talep edilen<span class="k-ikon">${ikon("m2")}</span></div><div class="k-deger">${sayi(sip.reduce((a, s) => a + s.Talep_m2, 0))}<small>m²</small></div><div class="k-alt">Tüm siparişler</div></div>
    <div class="kart kpi vurgu"><div class="k-ust">Sevk edilen<span class="k-ikon">${ikon("sevk")}</span></div><div class="k-deger">${sayi(sip.reduce((a, s) => a + s.SevkEdilen_m2, 0))}<small>m²</small></div><div class="k-alt">Sevkiyatlarla karşılanan</div></div>
  </div>
  <div class="izgara i-3-2">
    <div class="kart"><div class="kart-bas"><div><h3>Siparişler</h3><p><code>vw_SiparisTakip</code> · açık siparişe tıklayın</p></div><button class="btn btn-ana" id="yeniSip">${ikon("arti")} Yeni sipariş</button></div>
      <div id="sipTablo"></div></div>
    <div class="kart" style="align-self:start">
      <div class="kart-bas"><div><h3>Sevkiyat oluştur</h3><p><code>sp_SevkiyatOlustur</code> · tek transaction</p></div></div>
      <div id="sevkAlan"></div></div>
  </div>`;
  $("#sipTablo").innerHTML = tablo([
    { ad: "#", f: r => `<b>${r.SiparisID}</b>` },
    { ad: "Müşteri ve tür", f: r => `<b style="font-weight:600">${esc(r.FirmaAdi)}</b><br><small class="soluk">${turEtiket(r.TurAdi)} · ${tarih(r.SiparisTarihi)}</small>` },
    { ad: "Sevk / talep", f: r => `<div style="min-width:150px">${barHtml(100 * r.SevkEdilen_m2 / r.Talep_m2, "yesil")}<small class="soluk">${sayi(r.SevkEdilen_m2)} / ${sayi(r.Talep_m2)} m²</small></div>` },
    { ad: "Tutar", sayi: true, f: r => tl(r.SiparisTutari_TL) },
    { ad: "Durum", f: r => durumRozet(r.Durum) },
    { ad: "", f: r => r.Durum === "Bekliyor" ? `<button class="btn btn-tehlike btn-kucuk" data-iptal="${r.SiparisID}">İptal</button>` : "" },
  ], sip, { tikla: true, secili: r => sec && r.SiparisID === sec.SiparisID });
  $$("#sipTablo tbody tr").forEach(tr => tr.onclick = e => {
    if (e.target.closest("[data-iptal]")) return;
    const s = sip[tr.dataset.i]; if (acik.includes(s)) location.hash = "siparis/" + s.SiparisID;
  });
  $$("[data-iptal]").forEach(b => b.onclick = async () => { await islem(() => api(`/siparisler/${b.dataset.iptal}/iptal`, {}), `Sipariş #${b.dataset.iptal} iptal edildi`); yonlendir(); });

  $("#yeniSip").onclick = () => modal(`<h3>Yeni sipariş</h3><p class="soluk">Birim fiyat boş bırakılırsa türün liste fiyatı kullanılır.</p>
    <form id="sipForm" class="form-izgara" style="margin-top:16px">
      <label class="alan tam">Müşteri<select name="MusteriID">${TANIM.musteriler.map(m => `<option value="${m.MusteriID}">${esc(m.FirmaAdi)} · ${esc(m.Ulke)}</option>`).join("")}</select></label>
      <label class="alan">Mermer türü<select name="TurID">${TANIM.turler.map(t => `<option value="${t.TurID}">${esc(t.TurAdi)} · ${sayi(t.SatisFiyati_m2)} ₺</option>`).join("")}</select></label>
      <label class="alan">Talep (m²)<input name="Talep_m2" type="number" min="1" value="150" required></label>
      <label class="alan tam">Birim fiyat (₺/m²)<input name="BirimFiyat_m2" type="number" min="1" placeholder="liste fiyatı"></label>
      <div class="modal-alt tam"><button type="button" class="btn btn-ikincil" data-kapat>Vazgeç</button><button class="btn btn-ana">Siparişi kaydet</button></div>
    </form>`, k => $("#sipForm", k).onsubmit = async e => {
      e.preventDefault();
      const d = Object.fromEntries(new FormData(e.target));
      const s = await islem(() => api("/siparisler", { MusteriID: +d.MusteriID, TurID: +d.TurID, Talep_m2: +d.Talep_m2, BirimFiyat_m2: d.BirimFiyat_m2 ? +d.BirimFiyat_m2 : null }), s => `Sipariş #${s.SiparisID} oluşturuldu`);
      modalKapat(); location.hash = "siparis/" + s.SiparisID;
    });

  // sevkiyat oluşturucu
  if (!sec) { $("#sevkAlan").innerHTML = `<div class="bos">Açık sipariş yok.</div>`; return; }
  let tumu = false;
  const sevkCiz = async () => {
    const kasalar = (await api("/kasalar?durum=" + encodeURIComponent("Kapalı"))).filter(k => tumu || k.TurAdi === sec.TurAdi);
    const secilen = new Set();
    $("#sevkAlan").innerHTML = `
      <div class="onizleme" style="margin-bottom:14px"><span>Sipariş <b>#${sec.SiparisID}</b></span><span>${esc(sec.FirmaAdi)}</span><span>${turEtiket(sec.TurAdi)}</span><span>Kalan <b>${sayi(sec.Kalan_m2)} m²</b></span></div>
      <label class="anahtar" style="margin-bottom:10px"><input type="checkbox" id="sevkTum" ${tumu ? "checked" : ""}> Diğer türlerin kasalarını da göster</label>
      <div class="tablo-sar" style="max-height:300px">${kasalar.length ? `<table><thead><tr><th></th><th>Kasa</th><th>Tür</th><th class="sayi">Alan</th></tr></thead><tbody>${
        kasalar.map(k => `<tr class="tiklanir" data-k="${k.KasaID}" data-m="${k.ToplamAlan_m2}"><td><input type="checkbox" style="width:auto;accent-color:#6A1128"></td><td><b>${esc(k.KasaKod)}</b></td><td>${turEtiket(k.TurAdi, k.RenkKodu)}</td><td class="sayi">${sayi(k.ToplamAlan_m2, 1)} m²</td></tr>`).join("")
      }</tbody></table>` : `<div class="bos">Bu türde sevke hazır kasa yok.</div>`}</div>
      <div style="margin-top:14px" id="sevkOzet"></div>
      <label class="alan" style="margin-top:14px">Araç plakası<input id="arac" value="23 ABC 101"></label>
      <button class="btn btn-ana btn-genis" style="margin-top:14px" id="sevkBtn" disabled>${ikon("sevk")} Sevkiyatı oluştur</button>`;
    const ozet = () => {
      const m2 = [...secilen].reduce((a, id) => a + +$(`[data-k="${id}"]`).dataset.m, 0);
      $("#sevkOzet").innerHTML = `${barHtml(100 * m2 / Math.max(sec.Kalan_m2, 1), m2 > sec.Kalan_m2 ? "sari" : "yesil")}<small class="soluk">${secilen.size} kasa · ${sayi(m2, 1)} m² seçildi / kalan ${sayi(sec.Kalan_m2)} m²</small>`;
      $("#sevkBtn").disabled = !secilen.size;
    };
    $$("#sevkAlan tr[data-k]").forEach(tr => tr.onclick = e => {
      const cb = tr.querySelector("input"); if (e.target !== cb) cb.checked = !cb.checked;
      cb.checked ? secilen.add(tr.dataset.k) : secilen.delete(tr.dataset.k); tr.classList.toggle("secili", cb.checked); ozet();
    });
    $("#sevkTum").onchange = e => { tumu = e.target.checked; sevkCiz(); };
    $("#sevkBtn").onclick = async () => {
      await islem(() => api("/sevkiyatlar", { SiparisID: sec.SiparisID, AracPlaka: $("#arac").value, Kasalar: [...secilen].map(Number) }),
        s => `Sevkiyat #${s.SevkiyatID}: ${s.KasaSayisi} kasa, ${sayi(s.Toplam_m2, 1)} m² yola çıktı`);
      yonlendir();
    };
    ozet();
  };
  sevkCiz();
};

// ---------------------------------------------------------- RAPORLAR
CIZ.raporlar = async ic => {
  const yil = new Date().getFullYear();
  ic.innerHTML = `
  <div class="kart"><div class="kart-bas"><div><h3>Aylık üretim matrisi</h3><p><code>EXEC sp_AylikUretimRaporu</code> · PIVOT ile tür × ay (m²)</p></div>
    <input type="number" id="yilIn" value="${yil}" min="2020" max="2100" style="width:110px"></div><div id="pivot"></div></div>
  <div class="izgara i-3-2">
    <div class="kart"><div class="kart-bas"><div><h3>Müşteri analizi</h3><p><code>sp_MusteriAnalizi</code> · CTE, RANK() ve kümülatif SUM() OVER</p></div></div>
      <div class="grafik"><canvas id="gPareto"></canvas></div><div id="musteriTablo" style="margin-top:16px"></div></div>
    <div class="kart" style="align-self:start"><div class="kart-bas"><div><h3>Dönem özeti</h3><p><code>fn_DonemUretimOzeti</code> · çok ifadeli tablo fonksiyonu</p></div></div>
      <div class="form-izgara"><label class="alan">Başlangıç<input type="date" id="bas" value="${yil}-07-01"></label><label class="alan">Bitiş<input type="date" id="bit" value="${new Date().toISOString().slice(0, 10)}"></label></div>
      <div id="donem" style="margin-top:14px"></div></div>
  </div>`;
  const pivotCiz = async () => {
    const r = await api("/rapor/aylik?yil=" + $("#yilIn").value);
    const ay = ["Ocak", "Subat", "Mart", "Nisan", "Mayis", "Haziran", "Temmuz", "Agustos", "Eylul", "Ekim", "Kasim", "Aralik"];
    const max = Math.max(1, ...r.flatMap(x => ay.map(a => x[a])));
    $("#pivot").innerHTML = r.length ? `<div class="tablo-sar isi"><table><thead><tr><th>Tür</th>${AYLAR.map(a => `<th class="sayi">${a}</th>`).join("")}<th class="sayi">Toplam</th></tr></thead><tbody>${
      r.map(x => `<tr><td>${turEtiket(x.TurAdi)}</td>${ay.map(a => { const v = x[a]; const o = v / max;
        return `<td class="h" style="background:rgba(106,17,40,${(o * 0.85).toFixed(3)});color:${o > .5 ? "#fff" : "inherit"}">${v ? sayi(v) : '<span class="soluk">·</span>'}</td>`; }).join("")}<td class="sayi"><b>${sayi(x.YilToplam)}</b></td></tr>`).join("")
    }</tbody></table></div>` : `<div class="bos">${$("#yilIn").value} yılına ait üretim yok.</div>`;
  };
  $("#yilIn").onchange = pivotCiz; pivotCiz();

  const m = await api("/rapor/musteri");
  grafik($("#gPareto"), {
    data: { labels: m.map(r => r.FirmaAdi.split(" ").slice(0, 2)),
      datasets: [
        { type: "bar", label: "Ciro (₺)", data: m.map(r => r.Ciro_TL), backgroundColor: "#6A1128", borderRadius: 6, yAxisID: "y", order: 2, maxBarThickness: 48 },
        { type: "line", label: "Kümülatif pay (%)", data: m.map(r => r.KumulatifPay_Yuzde), borderColor: "#C19A6B", backgroundColor: "#C19A6B", pointRadius: 4, tension: .25, yAxisID: "y2", order: 1 },
      ] },
    options: { maintainAspectRatio: false, plugins: { legend: { position: "bottom", labels: { usePointStyle: true, boxWidth: 8 } },
      tooltip: { callbacks: { label: c => c.dataset.yAxisID === "y" ? ` ${tl(c.raw)}` : ` Kümülatif %${sayi(c.raw, 1)}` } } },
      scales: { x: { grid: { display: false }, ticks: { maxRotation: 0, autoSkip: false, font: { size: 11 } } }, y: eksen({ ticks: { callback: v => kisaTl(v) } }),
        y2: { position: "right", min: 0, max: 100, grid: { display: false }, border: { display: false }, ticks: { callback: v => "%" + v } } } },
  });
  $("#musteriTablo").innerHTML = tablo([
    { ad: "Sıra", f: r => `<b>${r.Sira}</b>` }, { ad: "Müşteri", k: "FirmaAdi" }, { ad: "Ülke", k: "Ulke" },
    { ad: "Sevk", sayi: true, f: r => sayi(r.SevkEdilen_m2) + " m²" }, { ad: "Ciro", sayi: true, f: r => tl(r.Ciro_TL) },
    { ad: "Pay", sayi: true, f: r => "%" + sayi(r.CiroPayi_Yuzde, 1) },
  ], m);
  const donemCiz = async () => {
    const r = await api(`/rapor/donem?bas=${$("#bas").value}&bit=${$("#bit").value}`);
    $("#donem").innerHTML = tablo([
      { ad: "Tür", f: x => turEtiket(x.TurAdi) },
      { ad: "Plaka", sayi: true, k: "PlakaAdedi" }, { ad: "Üretim", sayi: true, f: x => sayi(x.Uretim_m2) + " m²" },
      { ad: "Fire", sayi: true, f: x => x.OrtalamaFire == null ? "—" : "%" + sayi(x.OrtalamaFire, 1) },
    ], r, { bos: "Bu dönemde üretim yok." });
  };
  $("#bas").onchange = $("#bit").onchange = donemCiz; donemCiz();
};

// ---------------------------------------------------------- SİSTEM
CIZ.sistem = async ic => {
  let tablo_ = "";
  const ciz = async () => {
    const s = await api("/sistem" + (tablo_ ? "?tablo=" + encodeURIComponent(tablo_) : ""));
    const ad = { USER_TABLE: "Tablo", VIEW: "Görünüm", SQL_STORED_PROCEDURE: "Saklı yordam", SQL_TRIGGER: "DML tetikleyici", DDL_TRIGGER: "DDL tetikleyici",
      SQL_SCALAR_FUNCTION: "Skaler fonksiyon", SQL_INLINE_TABLE_VALUED_FUNCTION: "Inline TVF", SQL_TABLE_VALUED_FUNCTION: "Çok ifadeli TVF", SEQUENCE_OBJECT: "Sequence" };
    const gruplar = Object.keys(ad).map(k => ({ k, l: s.nesneler.filter(n => n.Tur === k) })).filter(g => g.l.length);
    ic.innerHTML = `
    <div class="kart"><div class="kart-bas"><div><h3>Veritabanı nesneleri</h3><p><code>sys.objects</code> ve <code>sys.triggers</code> katalog görünümlerinden canlı okunur · toplam ${s.nesneler.length}</p></div></div>
      <div class="nesne-izgara">${gruplar.map(g => `<div class="nesne"><b>${g.l.length}</b><small>${ad[g.k]}</small></div>`).join("")}</div>
      <div style="margin-top:18px;display:flex;flex-direction:column;gap:12px">${gruplar.map(g => `<div><div class="soluk" style="font-size:12px;font-weight:600;margin-bottom:6px">${ad[g.k].toLocaleUpperCase("tr")}</div><div class="etiketler">${g.l.map(n => `<code>${esc(n.Ad)}</code>`).join("")}</div></div>`).join("")}</div>
    </div>
    <div class="kart"><div class="kart-bas"><div><h3>İşlem günlüğü</h3><p>Tetikleyici ve yordamların yazdığı son 150 kayıt · kullanıcı adı <code>SESSION_CONTEXT</code> ile gelir</p></div>
      <div class="secim" id="logFiltre"><button data-t="" class="${tablo_ ? "" : "aktif"}">Tümü</button>${s.tablolar.map(t => `<button data-t="${esc(t.Tablo)}" class="${t.Tablo === tablo_ ? "aktif" : ""}">${esc(t.Tablo)} · ${sayi(t.Adet)}</button>`).join("")}</div></div>
      <div class="log tablo-sar" style="padding:0 10px">${s.log.map(logSatir).join("")}</div></div>`;
    $("#logFiltre").onclick = e => { const b = e.target.closest("button"); if (b) { tablo_ = b.dataset.t; ciz(); } };
  };
  await ciz();
};

// ==========================================================================
//  OTURUM
// ==========================================================================
function girisGoster() { $("#uygulama").hidden = true; $("#giris").hidden = false; }
async function uygulamaAc(ben) {
  BEN = ben;
  TANIM = await api("/tanimlar");
  $("#kAd").textContent = ben.ad; $("#kYetki").textContent = ben.yetki;
  $("#avatar").textContent = ben.ad.split(" ").map(s => s[0]).join("").slice(0, 2).toLocaleUpperCase("tr");
  $("#bugun").textContent = new Date().toLocaleDateString("tr-TR", { weekday: "long", day: "numeric", month: "long", year: "numeric" });
  menuCiz();
  $("#giris").hidden = true; $("#uygulama").hidden = false;
  yonlendir();
}

$("#girisForm").onsubmit = async e => {
  e.preventDefault();
  const d = Object.fromEntries(new FormData(e.target));
  $("#girisHata").hidden = true;
  try { await uygulamaAc(await api("/giris", d)); location.hash ||= izinli()[0].id; }
  catch (err) { $("#girisHata").textContent = err.message.replace(/^\[\d+\]\s*/, ""); $("#girisHata").hidden = false; }
};
$("#cikisBtn").onclick = async () => { await api("/cikis", {}); location.hash = ""; girisGoster(); };
$("#modal").onclick = e => { if (e.target.id === "modal") modalKapat(); };
document.addEventListener("keydown", e => { if (e.key === "Escape") modalKapat(); });
window.addEventListener("hashchange", () => BEN && yonlendir());

api("/ben").then(uygulamaAc).catch(girisGoster);
