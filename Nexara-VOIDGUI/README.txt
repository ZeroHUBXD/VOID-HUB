วิธีติดตั้ง Nexara + VOIDGUI

1. วางไฟล์ทั้ง 3 ไฟล์ไว้ในโฟลเดอร์เดียวกัน:
   - Nexarasourcecode_VOIDGUI.lua
   - VOIDGUI_Converted.lua
   - VOIDGUI_Library.lua

2. ถ้า executor ใช้โฟลเดอร์ย่อย ให้สร้างโฟลเดอร์ใดโฟลเดอร์หนึ่ง:
   - Nexara Studio/Ui/
   - Nexara/Ui/
   แล้ววาง VOIDGUI_Converted.lua และ VOIDGUI_Library.lua ไว้ในนั้น

3. รัน Nexarasourcecode_VOIDGUI.lua

ไฟล์หลักจะค้นหา VOIDGUI_Converted.lua ก่อน GUI เดิม และไฟล์แปลงจะโหลด VOIDGUI_Library.lua จากโฟลเดอร์เดียวกัน

หมายเหตุ: เวอร์ชันนี้ทำ compatibility layer ระหว่าง API GUI เดิมกับ VOIDGUI เพื่อให้ callback เดิมยังถูกเรียกใช้ แต่ควรทดสอบในเกมจริง โดยเฉพาะเมนู Keybind และเมนูที่มี Sub-tab เนื่องจากสภาพแวดล้อมของ executor แต่ละตัวอาจแตกต่างกัน
