# 🌿 PranVaidya AI — Global Multi-Tradition Holistic Vaidya Platform

<<<<<<< HEAD
**Live Web Portal:** https://pranvaidya.com/web/
=======
**Live Web Portal:** https://pranvaidya.com/web/
>>>>>>> a2556ff4461e49ee97e614c8625156d9d2524c76
**Main Website:** https://pranvaidya.com/

## 🌟 Overview
**PranVaidya AI** is a multilingual, multi-tradition artificial intelligence platform uniting **Classical Ayurveda**, **Traditional Chinese Medicine (TCM)**, **Unani Tibb**, and **Traditional Home Remedies** across **10 global languages**.

## 🚀 Key Highlights
- **Triveni Sangam of Healing Sciences:** Unifies Ayurvedic *Tridosha* (Vata, Pitta, Kapha), TCM *Qi & Yin-Yang*, and Unani *Mizaj* (Temperament).
- **10 Global Languages (LTR & RTL):** English, Hindi (हिन्दी), Sanskrit (संस्कृतम्), Urdu (اردو), Bengali (বাংলা), Arabic (العربية), Chinese (中文), Spanish, French, and Portuguese.
- **Modular Model Architecture:** Preserves the base model (`suren60/Sarvashreshtha-AI-Vaidya-Final`) unmerged while attaching a separate Classical LoRA GGUF adapter (`suren60/Sarvashreshtha-AI-Vaidya-Classical-Adapter`) via `--lora`.
- **Deterministic Clinical Guardrails:** Enforces thermal-potency (*Virya*) safety for hyperacidity/Pitta, toxic herb blocks, and localized emergency alerts.

## 📁 Repository Structure
- `backend/modal_vaidya.py` — Serverless T4 GPU inference server & clinical post-processing pipeline
- `backend/dynamic_test.py` — Multilingual clinical test suite
- `web/` — Standalone responsive web client (`index.html`, `api.php`, `logo.jpeg`)
- `docs/` — Architecture & competitive analysis documentation
