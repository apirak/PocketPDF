# ไอเดีย App Icon สำหรับ PocketPDF

PocketPDF ย่อ PDF หลายไฟล์บน Mac เพื่อให้ส่งต่อได้ง่ายขึ้น ภาพหลักของทุกแบบเป็น **กระเป๋าเสื้อหรือกระเป๋ากางเกง** มีปากเปิดและแผงหน้าชัด ๆ ส่วนกระดาษพับมุมที่โผล่ออกมาบอกว่าแอปทำงานกับเอกสาร อ้างอิงสีมิ้นต์ของ [wireframe](../ai-planing/index.html) และทรงกระเป๋าจาก [ภาพคอนเซปต์สีน้ำเงินเดิม](../ai-planing/pocketpdf-concept.png)

![หกแบบเรียงจากซ้ายไปขวา แถวบนกระเป๋าเสื้อสีมิ้นต์ กระดาษใหญ่–เล็กในกระเป๋า และกระเป๋าพร้อมลูกศรลง แถวล่างกระเป๋ายีนส์ กระเป๋าซิป และกระเป๋าพร้อมกระดาษลายขนนก](pocketpdf-icon-concepts.png)

## หกแบบในภาพ

| ตำแหน่ง | แบบ | จุดเด่น | สิ่งที่ควรลองเมื่อย่อ |
| --- | --- | --- | --- |
| บนซ้าย | **Mint Pocket** | กระเป๋าเสื้อห้าเหลี่ยมสีมิ้นต์บนพื้นเขียวเข้ม มี PDF ขาวโผล่เพียงแผ่นเดียว อ่านชื่อ PocketPDF ได้ตรงที่สุด | คงฐานปลายแหลมตื้นและปากกระเป๋าให้ชัด แม้ตัดรอยเย็บออก |
| บนกลาง | **Big → Small** | เอกสารต้นฉบับอยู่ด้านหลัง สำเนาเล็กอยู่ด้านหน้าในกระเป๋าสีฟ้าอมเขียว สื่อผลการย่อด้วยขนาดสองระดับ | เพิ่มความต่างของความกว้างและความสว่างของสองแผ่น เพื่อให้ยังเห็นภาพก่อน–หลัง |
| บนขวา | **Press into Pocket** | กระเป๋ามะนาวบนพื้นเขียวมะกอกกับลูกศรลงบนกระดาษ เชื่อมกับการลากไฟล์เข้ามา | ลองปรับเป็นหัวลูกศรสองอันชี้เข้าหากันเมื่อเน้นคำว่า “ย่อ” เพราะหัวลูกศรลงในภาพร่างอาจสื่อดาวน์โหลด |
| ล่างซ้าย | **Denim Pocket** | กระเป๋ากางเกงยีนส์ ปากโค้งและขอบเย็บ สีกรมกับกระดาษครีม ทำให้เห็นความเป็นกระเป๋าจริงได้เร็ว | ใช้แนวตะเข็บเส้นเดียวและทรงกระเป๋าเป็นตัวจำเมื่อรายละเอียดผ้ายีนส์หายไป |
| ล่างกลาง | **Zip Pocket** | กระเป๋าซิปสีคอรัลและหูรูดขนาดใหญ่ ซิปให้ภาพของการบีบอัด | ให้กระดาษกับทรงกระเป๋าเด่นกว่าซิป เพราะซิปอาจชวนให้นึกว่าแอปสร้างไฟล์ ZIP |
| ล่างขวา | **Feather Pocket** | กระเป๋าหยกและขนนกบนเอกสาร สื่อว่าไฟล์เบาลง เหมาะกับภาพจำที่นุ่มกว่าแบบลูกศร | ลดขนนกให้เป็นเงารูปทรงชัดชิ้นเดียว แล้วดูว่ายังอ่านเป็นกระเป๋ากับเอกสารในขนาดเล็กหรือไม่ |

## แบบที่แนะนำให้ขึ้นต้นแบบ

**Mint Pocket** เหมาะเป็นตัวแรก เพราะทรงกระเป๋าเสื้อกับกระดาษพับมุมประกอบกันเป็นภาพจำที่ตรงชื่อและเห็นง่ายใน Dock ใช้พื้นเขียวเข้ม `#0C5153` กระเป๋ามิ้นต์ `#79F3CF` จาก wireframe และกระดาษขาวอุ่น `#F5F5EF` เป็นจุดเริ่มต้น

**Big → Small** เป็นตัวเทียบหลักถ้าต้องการให้ไอคอนบอกหน้าที่การย่อไฟล์ด้วย ลองใช้กระเป๋าทรงห้าเหลี่ยมเดียวกับ Mint Pocket แล้วเพิ่มแผ่นเล็กลงไป จะเห็นว่าภาพก่อน–หลังช่วยสื่อความหมายได้มากแค่ไหนเมื่อทรงกระเป๋าและสีเหมือนกัน

ลองย่อภาพร่างเป็น 64, 32 และ 16 px แล้ว ที่ 16 px ทรงปลายแหลมของ Mint Pocket ยังเห็นชัด ส่วนกระดาษสองใบของ Big → Small เริ่มอ่านรวมกันและขนนกของ Feather Pocket เหลือเพียงรอยสี จึงควรให้ความสำคัญกับทรงกระเป๋าและขอบเอกสารก่อนรายละเอียด การแสดงผลของไอคอนจริงให้ตรวจใน Icon Composer ตาม [แนวทางของ Apple สำหรับ PocketPDF](apple-icon-guidance.md)

ภาพเปรียบเทียบสร้างด้วย ImageGen ในตัว ใช้เป็นภาพร่างสำหรับเลือกทิศทาง งาน App Icon สำหรับ Xcode ต้องวาดเลเยอร์ของแบบที่เลือกและตรวจการแสดงผลบน Mac

<details>
<summary>Prompt ที่ใช้สร้างภาพร่าง</summary>

Use case: logo-brand. Make ONE concept comparison sheet for the original macOS PDF compression utility PocketPDF, landscape, exactly six icons in a precise evenly spaced 3-column by 2-row grid on a warm off-white studio sheet. Equal scale and equal margins. No labels, no text, no letters or numbers, no other illustrations. Each design has its own solid rounded-square tile and, as its dominant object, an unmistakable real garment pocket: open horizontal or gently scooped top lip, enclosing front panel, round or tapered bottom, and one restrained seam when appropriate. This is a patch pocket, no folder tab, no handles, no backpacks, no envelopes. A folded-corner paper partly emerging is secondary. Clean front-view vector-like brand exploration, large filled silhouette shapes, restrained material and soft shading for separation only, strong separation even at Dock scale. Top left: muted deep teal tile, mint pentagonal shirt pocket, one white upright folded-corner page. Top middle: charcoal-indigo tile, aqua scooped pocket with one large pale page behind a visibly smaller matte white page nesting in the pocket. Top right: moss tile, pistachio pocket and ivory folded-corner page with two short bold inward chevrons on the paper, clearly secondary to the pocket. Bottom left: pale blue tile, distinctive cobalt denim jeans pocket with curved opening and single continuous broad stitched edge, one cream document corner peeking out. Bottom middle: plum tile, warm coral compact utility pocket, one cream bent-corner page, a chunky diagonal zipper pull along the pocket lip (paper still very visible). Bottom right: deep petrol tile, jade open pocket, one folded-corner ivory document accented by a small mint feather silhouette printed on it as a hint at lower file weight. Entire framing is a concept board only, crisp editorial design presentation, each tile clearly isolated. No typography, no surrounding objects, no gradients needing heavy gloss.

</details>
