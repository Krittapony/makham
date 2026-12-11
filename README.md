# 🐟 ป้อนข้าวมะขาม

เกม 3D ป้อนอาหารเม็ดให้มะขาม ใช้ฟิสิกส์จริง

- กดค้างเพื่อเท ลากเพื่อเล็งชาม
- เติมให้พอดีกับที่มะขามขอ อย่าทำหก
- ไล่หนู เก็บของแปลก ระวังมะขามมาข่วน 😼

ตอนนี้มี 2 เวอร์ชัน:

| | อยู่ที่ | ทำด้วย |
|---|---|---|
| เวอร์ชัน Godot (ใหม่) | โฟลเดอร์ `godot/` | Godot 4.7 (GDScript) |
| เวอร์ชันเว็บเดิม | `index.html` | Three.js + Rapier |

## เปิดเวอร์ชัน Godot

1. ดาวน์โหลด Godot 4.7 (ตัวธรรมดา ไม่ใช่ .NET) จาก https://godotengine.org/download
2. เปิด Godot → **Import** → เลือกไฟล์ `godot/project.godot`
3. กด ▶ (F5) เพื่อเล่น

## อยากแก้อะไร ไปที่ไฟล์ไหน

| อยากแก้ | ไฟล์ |
|---|---|
| ข้อความจดหมายตอนจบ, ด่าน (จำนวนเม็ด, ลม, ชามขยับ), ราคาของในร้าน, คำพูดมะขาม | `godot/scripts/game_data.gd` |
| ขั้นตอนเกม (เท, เสิร์ฟ, คะแนน, หนู, มะขามข่วน) | `godot/scripts/main.gd` |
| หน้าตา/ท่าทางมะขาม, ปลอกคอ โบว์ มงกุฎ | `godot/scripts/cat.gd` |
| ห้อง, ชาม, เม็ดอาหาร | `room.gd`, `bowl.gd`, `food.gd`, `props.gd` |
| หน้าจอเมนู ร้านค้า ผลลัพธ์ | `godot/scripts/ui.gd` |
| เสียง | `godot/assets/sounds/` (ไฟล์ .wav เปลี่ยนเป็นเสียงอื่นได้เลย) |

ถ้าใส่อีโมจิตัวใหม่ในข้อความแล้วขึ้นเป็นสี่เหลี่ยม ให้รัน
`python3 tools/gen_emoji.py NotoColorEmoji.ttf` (ต้อง `pip install skia-python fonttools`)
เพื่อสร้างรูปอีโมจิใหม่

## ขึ้นเว็บ (GitHub Pages ฟรี)

ทุกครั้งที่ push เข้า `main` ไฟล์ `.github/workflows/godot-web.yml` จะ export เกมเป็นเว็บให้อัตโนมัติ
แต่จะ **ขึ้นเว็บจริงก็ต่อเมื่อ** ตั้งค่าไว้แบบนี้ครั้งเดียว:

1. ไปที่ repo บน GitHub → **Settings → Pages**
2. ตรง **Build and deployment → Source** เลือก **GitHub Actions**
3. ไปแท็บ **Actions** → **Godot web build** → **Run workflow** (หรือ push อะไรเข้า main สักครั้ง)

หลังจากนั้น
- หน้าแรกของเว็บ = เวอร์ชัน Godot
- `/classic/` = เวอร์ชันเว็บเดิม (เก็บไว้เผื่อ)

ถ้ายังไม่ได้เปลี่ยน Source เว็บเดิมจะยังขึ้นเหมือนเดิม ไม่มีอะไรเสีย

ไฟล์เว็บที่ export แล้วดาวน์โหลดได้จากหน้า Actions (artifact ชื่อ `makham-web`)
และมีภาพหน้าจอตัวอย่างใน artifact `screenshots`

### ทดสอบเว็บในเครื่อง

```
godot --headless --path godot --export-release "Web" build/web/index.html
python3 -m http.server -d godot/build/web 8000
```
แล้วเปิด http://localhost:8000

## เครดิต

- ฟอนต์ [Mali](https://fonts.google.com/specimen/Mali) และ [Noto Color Emoji](https://github.com/googlefonts/noto-emoji) — SIL Open Font License (ดู `godot/assets/fonts/`)
- เสียงและลายผิวทั้งหมดสร้างด้วยโค้ด (`tools/gen_assets.py`)
