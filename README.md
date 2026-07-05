<div align="center">

<img src="assets/icon/icon.png" width="110" alt="CeyhanCAD logosu">

# CeyhanCAD

**Profesyonel, hafif ve mobil odaklı 2D CAD uygulaması**

Android ve iOS için Flutter ile geliştirilmiş; AOT derlenen, GPU hızlandırmalı native bir çizim motoru.

[![Build](https://github.com/istek26/Ceyhancad/actions/workflows/build.yml/badge.svg)](https://github.com/istek26/Ceyhancad/actions/workflows/build.yml)
[![Release](https://img.shields.io/github/v/release/istek26/Ceyhancad?label=s%C3%BCr%C3%BCm)](https://github.com/istek26/Ceyhancad/releases/latest)
[![License: MIT](https://img.shields.io/badge/lisans-MIT-blue.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.44-02569B?logo=flutter)](https://flutter.dev)

[📥 İndir](#-indirme-ve-kurulum) • [✨ Özellikler](#-özellikler) • [⌨️ Kullanım](#%EF%B8%8F-kullanım) • [🛠 Kaynaktan derleme](#-kaynaktan-derleme)

</div>

---

## ✨ Özellikler

### Çizim araçları
| Araç | Açıklama |
|------|----------|
| **Çizgi** | Zincirleme çizgi çizimi (her tıklama yeni segment) |
| **Çoklu çizgi** | Açık ya da kapalı poligonlar |
| **Dikdörtgen** | İki köşe ile |
| **Daire** | Merkez + yarıçap (nokta ile ya da sayı girerek) |
| **Yay** | Merkez, başlangıç ve bitiş açısı ile |
| **Elips** | Merkez ve iki eksen ucu ile, döndürülmüş elipsler dahil |
| **Yazı** | Serbest metin, katman rengiyle |
| **Ölçülendirme** | Hizalı ölçü: uzatma çizgileri, oklar ve otomatik ölçü metni |

### Düzenleme
- **Taşı / Kopyala / Döndür / Aynala / Ölçekle** — baz nokta ve referansla, hayalet önizlemeli
- **Pencere seçimi** — soldan sağa *içine alan*, sağdan sola *kesen* seçim (AutoCAD alışkanlığı)
- **Sınırsız katman** — renk, görünürlük ve kilit; katman silinince nesneler güvenle aktarılır
- **100 adım geri al / yinele**

### Hassas çizim
- **Nesne kenetlenmesi (OSNAP)** — uç, orta, merkez ve çeyrek noktaları; şekilli imleç işaretleri
- **Izgara kenetlenmesi** ve **uyarlanabilir ızgara** (zoom'a göre 10'un katlarına oturur)
- **Orto modu** — yatay/dikey kısıtlama
- **Komut satırı** — `daire`, `çizgi`, `taşı` gibi Türkçe/İngilizce komutlar; `100,50` mutlak,
  `@40,0` göreli, `@25<45` kutupsal koordinat girişi

### Dosya
- **`.ceycad`** (JSON) kaydet / aç
- **DXF dışa aktarma** — AutoCAD R12; AutoCAD, LibreCAD, QCAD ve benzerleriyle uyumlu
- **PNG dışa aktarma** — yüksek çözünürlüklü görüntü

### Dokunmatik + fare
- Tek parmak: çizim ve seçim • İki parmak: kaydırma ve yakınlaştırma
- Fare tekerleği: imlece zoom • Orta tuş: kaydırma • Sağ tık: işlemi bitir
- Klavye kısayolları: `L` çizgi, `C` daire, `M` taşı, `Esc` iptal, `Ctrl+Z` geri al, `Z` sığdır…

---

## 📥 İndirme ve kurulum

En güncel sürüm: **[Releases sayfası](https://github.com/istek26/Ceyhancad/releases/latest)**

### Android
1. `CeyhanCAD-vX.Y.Z-android.apk` dosyasını indirin.
2. *Ayarlar → Güvenlik → Bilinmeyen kaynaklardan kuruluma izin ver* seçeneğini açın.
3. APK'ya dokunup kurun.

### iOS
Apple, App Store dışındaki uygulamalarda geliştirici imzası zorunlu kılar; bu nedenle
yayınlanan IPA **imzasızdır**. Kendi Apple kimliğinizle imzalayarak yükleyebilirsiniz:

- **[AltStore](https://altstore.io)** ya da **[Sideloadly](https://sideloadly.io)** ile
  `CeyhanCAD-vX.Y.Z-ios-unsigned.ipa` dosyasını cihazınıza yükleyin.
- Ücretsiz Apple kimliğiyle imza 7 gün geçerlidir; AltStore otomatik yeniler.

---

## ⌨️ Kullanım

### Komut satırı örnekleri
```text
daire          → daire aracına geç
5,5            → merkez (5, 5)
12.5           → yarıçap 12.5 birim

l              → çizgi aracı
0,0            → ilk nokta
@100,0         → 100 birim sağa
@100<90        → 100 birim, 90° yönünde (yukarı)
kapat          → çoklu çizgiyi kapat
```

### Kısayollar
| Tuş | İşlev | Tuş | İşlev |
|-----|-------|-----|-------|
| `S` | Seç | `M` | Taşı |
| `L` | Çizgi | `K` | Kopyala |
| `P` | Çoklu çizgi | `O` | Döndür |
| `R` | Dikdörtgen | `Y` | Aynala |
| `C` | Daire | `B` | Ölçekle |
| `A` | Yay | `U` | Mesafe ölç |
| `E` | Elips | `Z` | Çizime sığdır |
| `T` | Yazı | `Esc` | İptal |
| `D` | Ölçü | `Del` | Sil |
| `Ctrl+Z / Y` | Geri al / Yinele | `Ctrl+A` | Tümünü seç |

### Durum çubuğu
`SNAP` nesne kenetlenmesi • `GRID` ızgara kenetlenmesi • `ORTO` dik mod • `IZGARA` ızgara görünürlüğü

---

## 🛠 Kaynaktan derleme

```bash
git clone https://github.com/istek26/Ceyhancad.git
cd Ceyhancad
flutter pub get

# Android
flutter build apk --release

# iOS (macOS + Xcode gerektirir)
flutter build ios --release
```

Testler ve analiz:
```bash
flutter analyze
flutter test        # 19 birim + arayüz testi
```

### Sürüm yayınlama
`v*` etiketi push'landığında GitHub Actions dört adımda çalışır: analiz + testler,
Android APK derlemesi, iOS IPA derlemesi ve ikisini de ekleyen bir GitHub Release.

```bash
git tag v1.0.1 && git push origin v1.0.1
```

---

## 🏗 Mimari

```
lib/
├── main.dart           # Uygulama girişi ve tema
├── geom.dart           # Geometri çekirdeği (döndürme, aynalama, kenetlenme matematiği)
├── entities.dart       # Varlık modeli: çizim, seçim testi, dönüşümler, JSON
├── document.dart       # Belge: katmanlar, geri al/yinele
├── editor_state.dart   # Araç durum makinesi, kenetlenme, komut yorumlayıcı
├── painter.dart        # Kanvas ressamı: ızgara, varlıklar, önizleme, PNG çıktısı
├── editor_screen.dart  # Arayüz: palet, paneller, komut satırı, dokunma/fare
├── io.dart             # Kaydet/aç, DXF ve PNG dışa aktarma
└── dxf.dart            # AutoCAD R12 DXF yazıcı
```

- Dünya koordinatları **y-yukarı** (CAD standardı), açılar radyan ve CCW pozitif.
- Her varlık kendi çizimini, kenetlenme noktalarını ve dönüşümlerini kapsüller —
  yeni varlık türü eklemek tek sınıf eklemekten ibarettir.
- Geri al/yinele, belge anlık görüntüleriyle (snapshot) çalışır.

## 🗺 Yol haritası
- [ ] DXF **içe** aktarma
- [ ] Budama (trim) ve uzatma (extend)
- [ ] Öteleme (offset) aracı
- [ ] Açısal ve yarıçap ölçülendirme
- [ ] Tarama (hatch) desenleri
- [ ] Google Play / App Store yayını

## 📄 Lisans
[MIT](LICENSE) © 2026 Ceyhan
