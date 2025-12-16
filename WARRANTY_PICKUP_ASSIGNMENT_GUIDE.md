# Where to Assign Driver for Warranty Pickup - Admin Guide

## 📍 Location: Warranty Claim Detail Screen

After approving a warranty claim with `resolution_type = 'repair'`, you can find and assign a driver for pickup **directly on the warranty claim detail screen**.

---

## 🔍 Step-by-Step Guide

### **Step 1: Approve the Warranty Claim**

1. Go to **Admin Dashboard** → **Warranties Management** → **Claims Tab**
2. Click on a warranty claim with status `'submitted'`
3. In the **"Update Claim Status"** section:
   - Set **Status** to `'approved'`
   - Set **Resolution Type** to `'repair'`
   - Click **"Update Claim"**

### **Step 2: Pickup Assignment is Created Automatically**

✅ **What Happens:**
- System automatically creates a pickup delivery assignment
- Assignment status: `'assigned'`
- Assignment type: `'warranty_pickup'`
- **No driver is assigned yet** - you need to assign one

### **Step 3: View Pickup Assignment**

**On the same warranty claim detail screen**, scroll down to see:

**"Pickup Assignment" Section** (appears when claim is `'approved'` and `resolution_type = 'repair'`)

This section shows:
- ✅ Assignment status
- ✅ Assigned driver (if assigned) OR "Not assigned" button
- ✅ Scheduled date (if set)
- ✅ Time slot (if set)
- ✅ Notes (if any)

### **Step 4: Assign Driver**

**If driver is NOT assigned:**
- You'll see a button: **"Assign Driver for Pickup"**
- Click the button
- A bottom sheet will open with:
  - List of available drivers
  - Date picker for scheduled pickup date
  - Time slot selector
  - Notes field
- Select driver, date, time, and notes
- Click **"Assign Driver"**

**If driver IS already assigned:**
- You'll see the driver's name and phone number
- You can still update the assignment by clicking the button again

---

## 📱 Visual Guide

```
Warranty Claim Detail Screen
├── Claim Information
│   ├── Claim Number
│   ├── Status: "Approved" ✅
│   ├── Resolution Type: "Repair"
│   └── Customer Details
│
├── Description & Images
│
├── Pickup Assignment Section ← **HERE!**
│   ├── Status: "Assigned"
│   ├── Assigned Driver: "Not assigned"
│   └── [Assign Driver for Pickup] Button ← **CLICK THIS**
│
└── Update Claim Status
```

---

## 🔄 After Assigning Driver

**What Happens:**
1. ✅ Driver receives the pickup assignment in their dashboard
2. ✅ Driver can see:
   - Customer address (from original order)
   - Pickup date and time
   - Notes
   - Warranty claim number
3. ✅ Driver marks pickup as complete when they collect the furniture
4. ✅ System automatically creates production workflow for repair

---

## 📋 Quick Reference

**Where:** Warranty Claim Detail Screen → "Pickup Assignment" Section

**When:** After approving claim with `resolution_type = 'repair'`

**What to Do:**
1. Scroll to "Pickup Assignment" section
2. Click "Assign Driver for Pickup" button
3. Select driver, date, time, and add notes
4. Click "Assign Driver"

**Result:** Driver sees pickup assignment and can collect furniture

---

## ⚠️ Important Notes

### **If Pickup Assignment Doesn't Appear:**

1. **Check Claim Status:**
   - Must be `'approved'`
   - Must have `resolution_type = 'repair'`

2. **Refresh:**
   - Click the "Refresh" button in the Pickup Assignment section
   - Or reload the claim detail screen

3. **Check Database:**
   - Pickup assignment should be created automatically via trigger
   - If not created, check database logs

### **Multiple Assignments:**

- Each warranty claim can have:
  - **One pickup assignment** (for collecting defective furniture)
  - **One return assignment** (for delivering repaired furniture)
- Both appear in separate sections on the claim detail screen

---

## 🎯 Summary

**Location:** Warranty Claim Detail Screen → "Pickup Assignment" Section

**Action:** Click "Assign Driver for Pickup" button

**Result:** Driver receives assignment and can collect furniture

**Next Step:** Driver picks up → Production workflow created automatically

---

**That's it!** The pickup assignment is right there on the warranty claim detail screen after approval. No need to go to a separate screen! 🎉





























