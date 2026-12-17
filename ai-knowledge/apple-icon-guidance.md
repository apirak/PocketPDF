# แนวทางของ Apple สำหรับไอคอน PocketPDF

สรุปเอกสาร Apple ที่ตรวจเมื่อ 17 ธันวาคม 2026 โดยเลือกส่วนที่ใช้กับ PocketPDF ซึ่งเป็นแอปย่อ PDF บน Mac และรองรับ macOS 26.0 ขึ้นไปตาม [ข้อตกลงของโปรเจกต์](../docs/decisions.md)

## 1. Icons · สัญลักษณ์ในหน้าต่างแอป

- ให้แต่ละสัญลักษณ์สื่อแนวคิดหรือคำสั่งเดียว ใช้รูปทรงคุ้นตา คุมน้ำหนัก ขนาดที่ตาเห็น และระดับรายละเอียดให้เข้ากันกับไอคอนอื่นและข้อความข้าง ๆ [HIG · Icons — Best practices](https://developer.apple.com/design/human-interface-guidelines/icons#Best-practices)
- ใช้ SF Symbols สำหรับคำสั่งมาตรฐาน เช่น `gearshape` สำหรับ Settings ตามที่แอปใช้อยู่ ถ้าวาด glyph เพิ่ม ให้ใช้เวกเตอร์ PDF หรือ SVG และกำหนด accessibility label ตามหน้าที่ของตัวควบคุม เช่น “Settings” สำหรับปุ่มเฟือง [HIG · Icons](https://developer.apple.com/design/human-interface-guidelines/icons) · [HIG · SF Symbols](https://developer.apple.com/design/human-interface-guidelines/sf-symbols)
- วาดรูปกระเป๋าและกระดาษสำหรับ App Icon ขึ้นเอง ข้อกำหนด SF Symbols ห้ามนำสัญลักษณ์หรือภาพที่คล้ายจนอาจทำให้สับสนไปใช้ใน App Icon หรือโลโก้ สำหรับไฟล์ผลลัพธ์ของ PocketPDF ให้ใช้ภาพเอกสาร PDF ตามระบบ รูปแบบ Document Icon ที่ Apple อธิบายมีไว้สำหรับแทนชนิดเอกสาร [HIG · SF Symbols](https://developer.apple.com/design/human-interface-guidelines/sf-symbols) · [HIG · Icons — Platform considerations](https://developer.apple.com/design/human-interface-guidelines/icons#Platform-considerations)

## 2. App icons · รูปทรง เลเยอร์ และ Appearance

- เริ่มที่ canvas สี่เหลี่ยม **1024 × 1024 px** สำหรับ Mac ใช้ grid จาก Apple วางองค์ประกอบหลักใกล้กึ่งกลาง แล้วให้ระบบลง rounded mask เอง พื้นหลังควรทึบเต็มพื้นที่และใช้สีพื้นหรือ gradient เรียบ ๆ [HIG · App icons](https://developer.apple.com/design/human-interface-guidelines/app-icons) · [Apple Design Resources](https://developer.apple.com/design/resources/)
- ใช้รูปทรงทึบซ้อนกันและขอบชัด เหลือรายละเอียดเท่าที่จำเป็นเมื่อย่อเล็ก ให้ระบบสร้างเงาและไฮไลต์ตามเลเยอร์ สำหรับ PocketPDF ให้กระเป๋าเด่นที่สุด ใช้กระดาษพับมุมเป็นตัวบอกว่าเกี่ยวกับเอกสาร และเริ่มต้นโดยเว้นตัวอักษร PDF [HIG · App icons — Design](https://developer.apple.com/design/human-interface-guidelines/app-icons#Design) · [Visual effects](https://developer.apple.com/design/human-interface-guidelines/app-icons#Visual-effects)
- คงรูปทรงหลักให้จำได้ใน Default, Dark, Clear Light/Dark และ Tinted Light/Dark ระบบสร้าง appearance ที่ไม่ได้กำหนดให้ได้ ตรวจให้ปากกระเป๋าและกระดาษยังแยกจากกันด้วยค่าน้ำหนักสว่าง–มืดเมื่อสีเปลี่ยน [HIG · App icons — Appearances](https://developer.apple.com/design/human-interface-guidelines/app-icons#Appearances) · [Specifications](https://developer.apple.com/design/human-interface-guidelines/app-icons#Specifications)

## 3. สร้างไอคอนด้วย Icon Composer

1. เปิด **Xcode → Open Developer Tool → Icon Composer** แล้วบันทึกเป็น `AppIcon.icon` ตั้งพื้นหลังใน Composer และนำเข้า foreground เป็น SVG โดยใช้ PNG สำหรับเลเยอร์ที่มีรายละเอียดที่ SVG ที่เครื่องมือรองรับทำไม่ได้ ส่งออกเลเยอร์โดยเว้น mask เงา เบลอ และไฮไลต์ไว้ให้ Composer จัดการ [Apple · Creating your app icon using Icon Composer](https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer)
2. สำหรับ PocketPDF ลองเรียงจากหลังมาหน้าเป็นพื้นหลัง → ปากกระเป๋าด้านหลัง → กระดาษ → ตัวกระเป๋าด้านหน้า ตั้งชื่อเลเยอร์ให้ดูออกว่าอยู่ลำดับใด เอกสาร Xcode แนะนำให้จัดภาพที่นำเข้าเป็นไม่เกินสี่กลุ่ม [Apple · Organize layers into groups](https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer#Organize-layers-into-groups)
3. เลือก macOS แล้วตรวจ Default, Dark และ Mono ใน Composer เมนู Options ของ Mono ใช้ดู Clear และ Tinted ได้ เทียบ preview Effects 26 กับ 27 เพราะเอกสาร Apple ระบุว่า Refraction ไม่มีผลให้เห็นในระบบก่อน 27 ตรวจขอบกระดาษและปากกระเป๋าบนพื้นหลังหลายระดับความสว่าง [Apple · Creating your app icon using Icon Composer](https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer)
4. เพิ่ม `AppIcon.icon` เข้า app target และตั้ง **Target → General → App Icons and Launch Screen → App Icon** เป็น `AppIcon` โดยเว้นนามสกุล เมื่อเลือกไฟล์ Icon Composer แล้ว Xcode ใช้ไฟล์นั้นแทน AppIcon ของ asset catalog [Apple · Add your Icon Composer file to an Xcode project](https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer#Add-your-Icon-Composer-file-to-an-Xcode-project)

หน้า download ของ Icon Composer ระบุว่าเครื่องที่เปิดเครื่องมือรุ่นปัจจุบันต้องใช้ macOS Tahoe 26.4 ขึ้นไป ส่วน Deployment Target ของ PocketPDF คือ macOS 26.0 [Apple · Icon Composer](https://developer.apple.com/icon-composer/) · [ข้อตกลงของโปรเจกต์](../docs/decisions.md)

## 4. ตั้งค่าไอคอนผ่าน Asset Catalog

- ถ้าใช้ bitmap ให้สร้าง macOS **App Icon** ใน `Assets.xcassets` ใส่ภาพลงช่องตามขนาดที่ Xcode แสดง แล้วเลือกชุดนั้นใน **Target → General → App Icons and Launch Screen** เอกสาร Xcode ระบุให้จัดภาพตามช่องขนาดของ macOS เมื่อใช้เส้นทางนี้ [Apple · Configuring your app icon using an asset catalog](https://developer.apple.com/documentation/xcode/configuring-your-app-icon)
- HIG ระบุว่าระบบพยายามแยก foreground ออกจาก background ให้กับไอคอน bitmap โดยอัตโนมัติ ถ้าต้องการคุมขอบและการแยกชั้นของกระเป๋ากับกระดาษ ให้เริ่มจาก Icon Composer [HIG · App icons — Icon formats](https://developer.apple.com/design/human-interface-guidelines/app-icons#Icon-formats)
- ถ้าใช้ asset catalog และส่ง Mac App Store ในอนาคต เอกสารระบุช่อง **App Store - 2x** สำหรับ macOS แผนรุ่นแรกของ PocketPDF คือแจกผ่านเว็บ [Apple · Specify an App Store icon](https://developer.apple.com/documentation/xcode/configuring-your-app-icon#Specify-an-App-Store-icon) · [PocketPDF Blueprint](../ai-planing/index.html)

เมื่อลงไอคอนจริง ให้ตรวจใน Dock, Finder, Spotlight และตัวสลับแอปด้วย build ที่รันบน Mac โดยเริ่มจาก macOS 26 และเทียบกับรุ่นใหม่ที่มีให้ทดสอบ สำหรับภาพและเกณฑ์เลือกแบบ ดู [ไอเดียไอคอน PocketPDF](pocketpdf-icon-concepts.md)
