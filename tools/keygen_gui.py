#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
===============================================================
  MG-Raqeem Gym - Master License Generator GUI (Windows App)
  RSA-2048 Asymmetric RS256 Keygen Tool with Multilingual Paste Support
===============================================================
"""

import sys
import datetime
import tkinter as tk
from tkinter import ttk, messagebox
import jwt

PRIVATE_KEY_PEM = b'''
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
'''

def generate_license(machine_id: str, days_valid: int, client_name: str = "", tier: str = "premium") -> str:
    clean_id = machine_id.strip().upper()
    now_utc = datetime.datetime.now(datetime.timezone.utc)
    expiry = now_utc + datetime.timedelta(days=days_valid)
    
    payload = {
        'machine_id': clean_id,
        'client': client_name.strip(),
        'tier': tier.strip().lower(),
        'exp': int(expiry.timestamp()),
        'iat': int(now_utc.timestamp()),
    }
    
    return jwt.encode(payload, PRIVATE_KEY_PEM, algorithm='RS256')

class KeygenApp(tk.Tk):
    def __init__(self):
        super().__init__()
        self.title("MG-Raqeem Gym - مولد التراخيص الرسمي")
        self.geometry("640x780")
        self.resizable(False, False)
        self.configure(bg="#0F172A")
        
        self.setup_ui()
        
    def setup_ui(self):
        # Header Frame
        header_frame = tk.Frame(self, bg="#1E293B", padx=20, pady=16)
        header_frame.pack(fill="x")
        
        lbl_title = tk.Label(
            header_frame,
            text="MG-Raqeem Gym - مولد تراخيص التشغيل 🔐",
            font=("Segoe UI", 16, "bold"),
            fg="#F8FAFC",
            bg="#1E293B"
        )
        lbl_title.pack(anchor="e")
        
        lbl_sub = tk.Label(
            header_frame,
            text="نظام التشفير غير المتماثل RSA-2048 - إصدار وتفعيل رخص العملاء",
            font=("Segoe UI", 10),
            fg="#94A3B8",
            bg="#1E293B"
        )
        lbl_sub.pack(anchor="e", pady=(4, 0))
        
        # Body Frame
        body = tk.Frame(self, bg="#0F172A", padx=24, pady=16)
        body.pack(fill="both", expand=True)
        
        # 1. Machine ID Section
        mid_header = tk.Frame(body, bg="#0F172A")
        mid_header.pack(fill="x", pady=(0, 4))
        
        lbl_mid = tk.Label(
            mid_header, 
            text="كود جهاز العميل (Machine ID) * :", 
            font=("Segoe UI", 11, "bold"), 
            fg="#38BDF8", 
            bg="#0F172A"
        )
        lbl_mid.pack(side="right")
        
        btn_paste = tk.Button(
            mid_header,
            text="📋 لصق من الحافظة",
            font=("Segoe UI", 9, "bold"),
            bg="#0284C7",
            fg="#FFFFFF",
            activebackground="#0369A1",
            activeforeground="#FFFFFF",
            relief="flat",
            cursor="hand2",
            padx=10,
            pady=2,
            command=self.on_paste_mid
        )
        btn_paste.pack(side="left")
        
        self.entry_mid = tk.Entry(
            body, 
            font=("Consolas", 12), 
            bg="#1E293B", 
            fg="#FFFFFF", 
            insertbackground="#FFFFFF", 
            relief="flat", 
            bd=8
        )
        self.entry_mid.pack(fill="x", pady=(0, 12))
        
        # Enable Right Click & Keyboard bindings for Paste
        self._setup_context_menu(self.entry_mid)
        self._bind_paste_keys(self.entry_mid)
        
        # 2. Client Name
        lbl_client = tk.Label(body, text="اسم الجيم / العميل (اختياري) :", font=("Segoe UI", 11, "bold"), fg="#94A3B8", bg="#0F172A")
        lbl_client.pack(anchor="e", pady=(0, 4))
        
        self.entry_client = tk.Entry(body, font=("Segoe UI", 11), bg="#1E293B", fg="#FFFFFF", insertbackground="#FFFFFF", relief="flat", bd=8)
        self.entry_client.pack(fill="x", pady=(0, 14))
        self._setup_context_menu(self.entry_client)
        self._bind_paste_keys(self.entry_client)
        
        # 3. License Tier Selection
        lbl_tier = tk.Label(body, text="نوع باقة الترخيص (License Tier) * :", font=("Segoe UI", 11, "bold"), fg="#F59E0B", bg="#0F172A")
        lbl_tier.pack(anchor="e", pady=(0, 6))

        self.tier_var = tk.StringVar(value="premium")
        tier_frame = tk.Frame(body, bg="#1E293B", padx=12, pady=6)
        tier_frame.pack(fill="x", pady=(0, 12))

        rb_pro = tk.Radiobutton(
            tier_frame, text="👑 الباقة الاحترافية الشاملة (MG-Raqeem PRO) - واتساب، بوفيه، شيفتات، PT",
            value="premium", variable=self.tier_var,
            font=("Segoe UI", 10, "bold"), fg="#F59E0B", bg="#1E293B",
            selectcolor="#0F172A", activebackground="#1E293B", activeforeground="#FBBF24"
        )
        rb_pro.pack(anchor="e", pady=2)

        rb_std = tk.Radiobutton(
            tier_frame, text="🛡️ الباقة العادية الأساسية (Standard) - أعضاء، حضور، اشتراكات، مدفوعات بسيطة",
            value="standard", variable=self.tier_var,
            font=("Segoe UI", 10), fg="#E2E8F0", bg="#1E293B",
            selectcolor="#0F172A", activebackground="#1E293B", activeforeground="#38BDF8"
        )
        rb_std.pack(anchor="e", pady=2)

        # 4. Validity Period
        lbl_days = tk.Label(body, text="فترة صلاحية الترخيص :", font=("Segoe UI", 11, "bold"), fg="#E2E8F0", bg="#0F172A")
        lbl_days.pack(anchor="e", pady=(0, 6))
        
        self.days_var = tk.IntVar(value=365)
        
        days_frame = tk.Frame(body, bg="#0F172A")
        days_frame.pack(fill="x", pady=(0, 14))
        
        options = [
            ("تجريبي (30 يوم)", 30),
            ("ربع سنوي (90 يوم)", 90),
            ("نصف سنوي (180 يوم)", 180),
            ("سنة كاملة (365 يوم)", 365),
            ("سنتين (730 يوم)", 730),
            ("مدى الحياة (10 سنوات)", 3650),
        ]
        
        for text, val in options:
            rb = tk.Radiobutton(
                days_frame, text=text, value=val, variable=self.days_var,
                font=("Segoe UI", 10), fg="#F1F5F9", bg="#0F172A",
                selectcolor="#1E293B", activebackground="#0F172A", activeforeground="#38BDF8"
            )
            rb.pack(anchor="e", pady=1)
            
        # Generate Button
        btn_gen = tk.Button(
            body, text="توليد كود التفعيل الآن 🚀",
            font=("Segoe UI", 12, "bold"), bg="#10B981", fg="#FFFFFF",
            activebackground="#059669", activeforeground="#FFFFFF",
            relief="flat", cursor="hand2", padx=16, pady=8, command=self.on_generate
        )
        btn_gen.pack(fill="x", pady=(4, 12))
        
        # 5. Result Area
        lbl_res = tk.Label(body, text="كود الترخيص الناتج (انسخه وارسله للعميل):", font=("Segoe UI", 11, "bold"), fg="#38BDF8", bg="#0F172A")
        lbl_res.pack(anchor="e", pady=(0, 4))
        
        self.txt_result = tk.Text(body, height=4, font=("Consolas", 10), bg="#1E293B", fg="#4ADE80", relief="flat", bd=8, wrap="char")
        self.txt_result.pack(fill="x", pady=(0, 8))
        self._setup_text_context_menu(self.txt_result)
        
        btn_copy = tk.Button(
            body, text="نسخ كود الترخيص إلى الحافظة 📋",
            font=("Segoe UI", 10, "bold"), bg="#3B82F6", fg="#FFFFFF",
            activebackground="#2563EB", activeforeground="#FFFFFF",
            relief="flat", cursor="hand2", pady=8, command=self.on_copy
        )
        btn_copy.pack(fill="x")
        
    def _bind_paste_keys(self, widget):
        widget.bind("<Control-v>", lambda e: self._handle_paste(widget))
        widget.bind("<Control-V>", lambda e: self._handle_paste(widget))
        widget.bind("<Control-Key-v>", lambda e: self._handle_paste(widget))
        widget.bind("<Control-Key-V>", lambda e: self._handle_paste(widget))
        widget.bind("<Control-Key-Arabic_ra>", lambda e: self._handle_paste(widget))

    def _handle_paste(self, widget):
        try:
            text = self.clipboard_get()
            if isinstance(widget, tk.Entry):
                try:
                    widget.delete(tk.SEL_FIRST, tk.SEL_LAST)
                except tk.TclError:
                    pass
                widget.insert(tk.INSERT, text)
                return "break"
        except Exception:
            pass

    def _setup_context_menu(self, widget):
        menu = tk.Menu(widget, tearoff=0, bg="#1E293B", fg="#FFFFFF", activebackground="#38BDF8", activeforeground="#0F172A")
        menu.add_command(label="لصق (Paste)", command=lambda: self._handle_paste(widget))
        menu.add_command(label="مسح الكل (Clear)", command=lambda: widget.delete(0, tk.END))
        
        def show_menu(event):
            menu.tk_popup(event.x_root, event.y_root)
            return "break"
            
        widget.bind("<Button-3>", show_menu)

    def _setup_text_context_menu(self, widget):
        menu = tk.Menu(widget, tearoff=0, bg="#1E293B", fg="#FFFFFF", activebackground="#38BDF8", activeforeground="#0F172A")
        menu.add_command(label="نسخ الكل (Copy All)", command=self.on_copy)
        menu.add_command(label="تحديد الكل (Select All)", command=lambda: widget.tag_add(tk.SEL, "1.0", tk.END))
        
        def show_menu(event):
            menu.tk_popup(event.x_root, event.y_root)
            return "break"
            
        widget.bind("<Button-3>", show_menu)

    def on_paste_mid(self):
        try:
            clip = self.clipboard_get().strip()
            if clip:
                self.entry_mid.delete(0, tk.END)
                self.entry_mid.insert(0, clip)
        except Exception:
            messagebox.showwarning("تنبيه", "الحافظة فارغة أو لا تحتوي على نص صالح")

    def on_generate(self):
        mid = self.entry_mid.get().strip()
        if not mid:
            messagebox.showerror("خطأ", "برجاء إدخال كود جهاز العميل (Machine ID)")
            return
            
        days = self.days_var.get()
        client = self.entry_client.get().strip()
        
        try:
            token = generate_license(mid, days, client, tier=self.tier_var.get())
            self.txt_result.delete("1.0", tk.END)
            self.txt_result.insert(tk.END, token)
            
            exp_date = datetime.date.today() + datetime.timedelta(days=days)
            messagebox.showinfo("تم بنجاح", f"تم توليد كود الترخيص بنجاح!\nنوع الباقة: {self.tier_var.get().upper()}\nتاريخ الانتهاء: {exp_date.strftime('%Y-%m-%d')}")
        except Exception as e:
            messagebox.showerror("خطأ", f"حدث خطأ أثناء التوليد: {e}")
            
    def on_copy(self):
        content = self.txt_result.get("1.0", tk.END).strip()
        if not content:
            messagebox.showwarning("تنبيه", "لا يوجد كود منسوخ لتوليده أولاً")
            return
        self.clipboard_clear()
        self.clipboard_append(content)
        messagebox.showinfo("تم النسخ", "تم نسخ كود الترخيص إلى الحافظة بنجاح، يمكنك إرساله للعميل الآن!")

if __name__ == '__main__':
    app = KeygenApp()
    app.mainloop()
