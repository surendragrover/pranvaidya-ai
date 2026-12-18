import os
import sys
import modal

# मॉडल को बार-बार डाउनलोड से बचाने के लिए Modal Volume (कोल्ड स्टार्ट 65s -> 8s!)
model_cache = modal.Volume.from_name("vaidya-hf-cache", create_if_missing=True)

# 1. Modal कंटेनर इमेज
vaidya_image = (
    modal.Image.debian_slim(python_version="3.11")
    .pip_install(
        "torch",
        "transformers",
        "accelerate",
        "bitsandbytes",
        "huggingface_hub",
        "peft",
        "fastapi[standard]",
        "pydantic"
    )
    .env({"HF_HOME": "/cache/huggingface"})
    .add_local_file("verified_diseases.json", "/root/verified_diseases.json")  # 30 जाँचे हुए रोग
)

app = modal.App("pranavaidya-gpu-server")

MODEL_ID = "suren60/Sarvashreshtha-AI-Vaidya-Final"
RULES_REPO = "suren60/Sarvashreshtha-AI-Vaidya-GGUF"
ADAPTER_ID = "suren60/Sarvashreshtha-AI-Vaidya-Classical-Adapter"  # LoRA: merge नहीं, PEFT से जोड़ा जाता है
FORMULA_ADAPTER_ID = "suren60/MedGemma-Formula-Vidhi-Adapter"

# ---------- Hark: प्रमेह (डायबिटीज़) guardrail + सफ़ाई ----------
import re as _re
_DM_WORDS = ["sugar", "diabet", "glucose", "madhumeh", "prameha", "शुगर", "मधुमेह", "प्रमेह", "डायबिटीज", "डायबिटीज़", "ਸ਼ੂਗਰ", "শুগার", "ডায়াবেটিস", "ஷுகர்", "நீரிழிவு", "سکر", "شوگر", "ذیابیطس", "السكري", "糖尿病", "血糖"]
_BLOCKED = ["noni", "नोनी", "niacin", "nux vomica", "कुचला", "alum", "फिटकरी", "arsenic", "संखिया", "mercury", "पारा", "parad", "पारद", "feet sole", "तलवों पर"]
_DM_WARN = {
    "Hindi": "🚨 चेतावनी: शुगर 300 mg/dL से ऊपर हो, या बहुत प्यास, उल्टी, साँस फूलना, बेहोशी या घाव हो, तो तुरंत डॉक्टर/अस्पताल जाएँ। इंसुलिन या डॉक्टर की दवा अपने आप बंद न करें; नीचे की सलाह सिर्फ़ सहायक है।",
    "English": "🚨 Warning: If blood sugar is above 300 mg/dL, or there is extreme thirst, vomiting, breathlessness, drowsiness or a wound, see a doctor/hospital immediately. Never stop insulin or prescribed medicine on your own; the advice below is only supportive.",
}
_DM_SAFE = {
    "Hindi": "शास्त्रीय सहायक उपाय (डॉक्टर की दवा के साथ): गुडमार, विजयसार, जामुन बीज चूर्ण, मेथी दाना, निशा-आमलकी (हल्दी + आंवला), गिलोय — मात्रा योग्य वैद्य से तय करवाएँ।",
    "English": "Classical supportive herbs (alongside your doctor's medicine): Gudmar, Vijaysar, Jamun seed powder, Fenugreek seeds, Nisha-Amalaki (turmeric + amla), Giloy — dose to be set by a qualified Vaidya.",
}

_SWEET = ["गुड़", "गुड ", "शहद", "चीनी", "शक्कर", "मिठाई", "मीठा", "मीठे", "मिश्री", "खांड", "jaggery", "honey", "sugar ", "sweets", "sweet ", "candy", "mishri", "madhura rasa"]
_STRONG_AVOID = ["अपथ्य", "वर्जित", "बिल्कुल", "न लें", "न खाएँ", "न खाएं", "बचें", "परहेज", "avoid", "apathya", "do not", "never", "strictly"]
_DM_DIET = {
    "Hindi": "पथ्य: जौ, बाजरा, मूंग दाल, करेला, लौकी, मेथी, हरी सब्ज़ियाँ, थोड़ी मात्रा में आंवला/जामुन। अपथ्य (बिल्कुल न लें): चीनी, गुड़, शहद, मिठाई, मीठे फल-रस, मैदा, सफ़ेद चावल ज़्यादा, तला खाना, दिन में सोना।",
    "English": "Pathya: barley, millet, moong dal, bitter gourd, bottle gourd, fenugreek, green vegetables, a little amla/jamun. Apathya (avoid completely): sugar, jaggery, honey, sweets, sweet juices, refined flour, excess white rice, fried food, daytime sleep.",
}
# हर भाषा की अपनी लिपि; बाकी लिपियों के अक्षर हटाए जाएँगे (Latin हमेशा allowed)
_SCRIPTS = {
    "devanagari": r"\u0900-\u097F", "gurmukhi": r"\u0A00-\u0A7F", "gujarati": r"\u0A80-\u0AFF",
    "bengali": r"\u0980-\u09FF", "tamil": r"\u0B80-\u0BFF", "telugu": r"\u0C00-\u0C7F",
    "arabic": r"\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF", "cjk": r"\u4E00-\u9FFF\u3000-\u303F\uFF00-\uFFEF",
    "cyrillic": r"\u0400-\u04FF", "greek": r"\u0370-\u03FF", "thai": r"\u0E00-\u0E7F",
}
_LANG_SCRIPT = {"Hindi": ["devanagari"], "Sanskrit": ["devanagari"], "Marathi": ["devanagari"], "Nepali": ["devanagari"],
                "Punjabi": ["gurmukhi"], "Gujarati": ["gujarati"], "Bengali": ["bengali"], "Tamil": ["tamil"], "Telugu": ["telugu"],
                "Urdu": ["arabic"], "Arabic": ["arabic"], "Persian": ["arabic"], "Chinese": ["cjk"], "English": []}
_JUNK = [(r"मेरी सहेली|मेरे दोस्त|मेरी प्यारी|प्रिय सखी", "आपके लिए"), (r"-?imbue", ""), (r"\bN/?A\b", "")]

def _clean_scripts(text, lang):
    allowed = _LANG_SCRIPT.get(lang)
    if allowed is None:
        allowed = ["devanagari"]
    for name, rng in _SCRIPTS.items():
        if name not in allowed:
            text = _re.sub("[" + rng + "]+", "", text)
    return text

def _is_term_dump(ln, lang):
    words = _re.findall(r"[A-Za-z][A-Za-z\-]+", ln)
    caps = [w for w in words if w[0].isupper()]
    if len(caps) >= 10:
        return True
    if lang != "English" and len(words) >= 18 and len(words) > 0.7 * max(1, len(ln.split())):
        return True
    if _re.search(r"\b(\w+)\b(?:\W+\1\b){2,}", ln):  # एक ही शब्द बार-बार
        return True
    return False

_FALLBACK = {
    "Hindi": "इस सवाल का भरोसेमंद शास्त्रीय उत्तर अभी नहीं बन पाया। कृपया लक्षण, कब से है, उम्र और चल रही दवाएँ लिखकर दोबारा पूछें। गंभीर या लगातार समस्या में डॉक्टर/वैद्य से मिलें।",
    "English": "I couldn't form a reliable classical answer to this just now. Please ask again with your symptoms, how long you've had them, your age and any medicines you take. For serious or persistent problems, see a doctor or qualified Vaidya.",
}
_CORPUS_LEAK = _re.compile(r"^\s*\d{1,4}\s+(chapter|अध्याय)\b|\bchapter\s+[ivx\d]+\s+introduction\b|\bthe present work is intended\b", _re.I)

def _is_degenerate(ln):
    """Hark v3: किताब-कॉर्पस का रिसाव या शब्दों की लंबी झड़ी (बिना विराम के) पहचानें"""
    if _CORPUS_LEAK.search(ln):
        return True
    words = ln.split()
    if len(words) < 45:
        return False
    stops = len(_re.findall(r"[.!?।॥;:]", ln))
    if len(words) / (stops + 1) > 45:   # 45+ शब्द बिना वाक्य-अंत के
        return True
    commas = len(_re.findall(r"[,،，]", ln))
    if len(words) > 120 and (stops + commas) < len(words) / 25:
        return True
    return False

def reply_is_degenerate(reply):
    body = [ln for ln in (reply or "").split("\n") if ln.strip()]
    if not body:
        return True
    bad = sum(len(ln) for ln in body if _is_degenerate(ln) or _is_term_dump(ln, "English"))
    return bad > 0.4 * sum(len(ln) for ln in body)

def hark_guardrail(user_msg, reply, lang):
    low_u = (user_msg or "").lower()
    is_dm = any(w in low_u for w in _DM_WORDS)
    key = "Hindi" if lang in ("Hindi", "Sanskrit", "Hinglish", "Marathi", "Nepali") else "English"
    # 1) फालतू निशान, दूसरी लिपि, junk शब्द
    reply = _re.sub(r"/{2,}|/\*|\*/|▶|\*{3,}", "", reply)
    reply = _clean_scripts(reply, lang)
    for pat, rep in _JUNK:
        reply = _re.sub(pat, rep, reply)
    # 2) पंक्ति-स्तर सफ़ाई
    lines, removed = [], False
    for ln in reply.split("\n"):
        l = ln.lower()
        if any(b in l for b in _BLOCKED) or _is_term_dump(ln, lang) or _is_degenerate(ln):
            removed = True; continue
        if is_dm and any(sw in l for sw in _SWEET) and not any(a in l for a in _STRONG_AVOID):
            removed = True; continue
        if _re.fullmatch(r"[\s\*\-•#:_.]*", ln) and ln.strip():
            continue  # सिर्फ़ bullet/निशान वाली खाली पंक्ति
        if _re.fullmatch(r"[\s\*\-•#]*[^:：\n]{1,40}[:：][\s\*_]*", ln):
            continue  # "मुख्य औषधि:" जैसी खाली heading
        lines.append(ln.rstrip())
    reply = "\n".join(lines)
    reply = _re.sub(r"[ \t]{2,}", " ", reply)
    reply = _re.sub(r"\n{3,}", "\n\n", reply).strip()
    # Hark v3: मॉडल का पूरा जवाब हट गया हो तो साफ़ संदेश
    core = "\n".join(l for l in reply.split("\n") if l.strip() and not l.strip().startswith("⚠️") and not _re.fullmatch(r"\s*#+[^\n]*#*\s*", l))
    if not core.strip() and not is_dm:
        reply = (_FALLBACK["Hindi"] if key == "Hindi" else _FALLBACK["English"]) + ("\n\n" + reply if reply.strip() else "")
    # 3) डायबिटीज़: चेतावनी + सही पथ्य-अपथ्य + शास्त्रीय विकल्प
    if is_dm:
        reply = _DM_WARN[key] + "\n\n" + reply + "\n\n" + _DM_DIET[key]
        if not any(h in reply.lower() for h in ["gudmar", "गुडमार", "vijaysar", "विजयसार"]):
            reply += "\n\n" + _DM_SAFE[key]
    return reply, removed

# ---------- Deterministic Verified Knowledge Routing (his design, 2026-12-10) ----------
import json
VERIFIED_FILE = "/root/verified_diseases.json"
try:
    with open(VERIFIED_FILE, "r", encoding="utf-8") as f:
        VERIFIED_DATA = json.load(f)
except FileNotFoundError:          # deploy मशीन पर (लोकल) फ़ाइल container path पर नहीं होती
    VERIFIED_DATA = []

def _kw_hit(query_lower, kw):
    k = kw.lower()
    # FIX (Hark): छोटे English शब्द ("bp", "uti", "tsh") पूरे शब्द के रूप में ही मिलें, नहीं तो "beautiful" में "uti" मिल जाता
    if k.isascii() and len(k) <= 4:
        return _re.search(r"(?<![a-z0-9])" + _re.escape(k) + r"(?![a-z0-9])", query_lower) is not None
    return k in query_lower

def check_verified_knowledge(user_query: str):
    query_lower = user_query.lower()
    for disease in VERIFIED_DATA:          # आपातकालीन रोग फ़ाइल में सबसे ऊपर हैं, इसलिए पहले मिलेंगे
        for kw in disease["keywords"]:
            if _kw_hit(query_lower, kw):
                parts = []
                if disease.get("warning"):
                    parts.append(disease["warning"])
                if disease.get("analysis"):
                    parts.append("### Traditional Treatment Analysis ###\n" + disease["analysis"])
                for label, key in (("Home Remedies", "home_remedies"), ("Classical Supportive Herbs", "classical_herbs"),
                                   ("Pathya (Recommended)", "pathya"), ("Apathya (Avoid)", "apathya"),
                                   ("Caution", "caution"), ("See a doctor if", "see_doctor")):
                    if disease.get(key):   # FIX (Hark): खाली खंड न दिखाएँ (आपातकालीन रोगों में सिर्फ़ चेतावनी है)
                        parts.append(f"**{label}:** {disease[key]}")
                parts.append("⚠️ *Educational guidance based on classical texts; consult a qualified Vaidya/doctor before starting any remedy.*")
                return "\n\n".join(parts)
    return None  # कोई मैच नहीं मिला, अब AI मॉडल चलाएं

@app.cls(
    image=vaidya_image,
    gpu="T4",                      # तेज़ और सबसे किफ़ायती GPU (2-3 सेकंड रिस्पॉन्स)
    volumes={"/cache/huggingface": model_cache},
    secrets=[modal.Secret.from_name("huggingface-secret")],
    scaledown_window=2,            # जवाब के 2 सेकंड बाद GPU बंद (Hark: यूज़र के कहने पर)
    timeout=300
)
class PranaVaidyaGPU:
    @modal.enter()
    def load_model(self):
        import torch
        from transformers import AutoModelForCausalLM, AutoTokenizer, BitsAndBytesConfig
        from huggingface_hub import hf_hub_download

        hf_token = os.environ["HF_TOKEN"]

        # 1. Hugging Face से 10/10 रूल इंजन डाउनलोड करें
        rules_path = hf_hub_download(
            repo_id=RULES_REPO,
            filename="pranavaidya_rules.py",
            token=hf_token,
            force_download=True,
            local_dir="/tmp/rules"
        )
        sys.path.insert(0, "/tmp/rules")
        from pranavaidya_rules import PranaVaidyaRuleEngine
        self.rules = PranaVaidyaRuleEngine

        # 2. 4-bit क्वांटाइज़्ड GPU मॉडल लोड करें
        bnb_config = BitsAndBytesConfig(
            load_in_4bit=True,
            bnb_4bit_quant_type="nf4",
            bnb_4bit_compute_dtype=torch.float32,  # FIX (Hark): Gemma3 float16 में overflow होकर CUDA assert देता है
        )
        self.tokenizer = AutoTokenizer.from_pretrained(MODEL_ID, token=hf_token)
        if self.tokenizer.pad_token is None:
            self.tokenizer.pad_token = self.tokenizer.eos_token

        self.model = AutoModelForCausalLM.from_pretrained(
            MODEL_ID,
            quantization_config=bnb_config,
            torch_dtype=torch.float32,
            device_map="auto",
            token=hf_token
        )
        # 3. Classical-Adapter (LoRA) को merge किए बिना जोड़ें
        from peft import PeftModel
        self.model = PeftModel.from_pretrained(self.model, ADAPTER_ID, adapter_name="default", token=hf_token, is_trainable=False)
        self.model.load_adapter(FORMULA_ADAPTER_ID, adapter_name="formula_vidhi", token=hf_token, is_trainable=False, force_download=True)
        self.model.set_adapter("default")
        lora_b = [p for n, p in self.model.named_parameters() if "lora_B" in n]
        self.adapter_info = {"adapter": ADAPTER_ID, "lora_B_tensors": len(lora_b),
                             "lora_B_nonzero": sum(1 for p in lora_b if p.abs().sum().item() > 0)}
        print("ADAPTER", self.adapter_info, flush=True)
        self.model.eval()
        model_cache.commit()

    @modal.fastapi_endpoint(method="POST")
    def consult(self, item: dict):
        import torch

        message = item.get("message", "")
        language = item.get("language", "Auto")
        tradition = item.get("tradition", "Holistic Vaidya (Ayurveda + TCM + Unani)")
        prakriti = item.get("prakriti", "Unknown")
        max_tokens = int(item.get("max_tokens", 280))

        # 1. पहले 30 जाँचे हुए रोगों की फ़ाइल में खोजें; मिला तो LoRA मॉडल नहीं चलेगा
        verified_reply = check_verified_knowledge(message)
        if verified_reply:
            return {"reply": verified_reply, "detected_language": "English",
                    "source": "verified_classical_kb", "engine": "PranVaidya Verified Classical KB"}

        detected_lang = (
            self.rules.detect_language_from_script(message, fallback="English")
            if language == "Auto"
            else language
        )

        history = item.get("history", [])  # पिछले संवाद (यदि मल्टी-टर्न चैट हो)

        adapter_req = str(item.get("adapter", "auto")).lower().strip()
        use_adapter = adapter_req not in ("0", "false", "no", "off")
        _formula_kw = (
            "vidhi", "विधि", "ratio", "proportion", "अनुपात", "मात्रा", "formula", "योग",
            "churna", "चूर्ण", "vati", "वटी", "guggulu", "गुग्गुलु", "avaleha", "अवलेह",
            "asava", "आसव", "arishta", "अरिष्ट", "kwath", "क्वाथ", "taila", "तैल",
            "ghrita", "घृत", "bhasma", "भस्म", "rasa", "रस", "sitopaladi", "avipattikar",
            "nisha-amalaki", "triphala", "vasavaleha", "unani", "यूनानी", "akhlat",
            "mizaj", "itrifal", "jawarish", "khamira", "majoon", "arq", "sharbat"
        )
        _is_formula = (
            adapter_req in ("formula", "formula_vidhi", "vidhi")
            or "unani" in tradition.lower()
            or any(k in message.lower() for k in _formula_kw)
        )
        active_adapter_name = ("Formula-Vidhi-Adapter" if _is_formula else "Classical-Adapter") if use_adapter else "None"
        if use_adapter:
            self.model.set_adapter("formula_vidhi" if _is_formula else "default")

        if _is_formula:
            messages = []
            for turn in history[-4:]:
                messages.append(turn)
            lang_note = "" if detected_lang.lower() == "english" else f" (Respond strictly in {detected_lang})"
            messages.append({"role": "user", "content": f"{message.strip()}{lang_note}"})
        else:
            system_prompt = self.rules.build_strict_system_prompt(detected_lang, tradition, prakriti)
            formatted_msg = self.rules.format_user_query(message, detected_lang)
            messages = [{"role": "system", "content": system_prompt}]
            for turn in history[-4:]:
                messages.append(turn)
            messages.append({"role": "user", "content": formatted_msg})

        # FIX (Hark): नए transformers में apply_chat_template एक dict लौटाता है, सीधे tensor नहीं
        enc = self.tokenizer.apply_chat_template(
            messages, tokenize=True, add_generation_prompt=True, return_tensors="pt", return_dict=True
        ).to("cuda")
        inputs = enc["input_ids"]

        # FIX (Hark): मॉडल परिचय के बाद <start_of_turn> निकालकर रुक जाता था; उसे दबाएँ, <end_of_turn> पर ही रुकें
        sot_id = self.tokenizer.convert_tokens_to_ids("<start_of_turn>")
        eot_id = self.tokenizer.convert_tokens_to_ids("<end_of_turn>")
        eos_ids = [i for i in {self.tokenizer.eos_token_id, eot_id} if i is not None]
        import contextlib
        ctx = contextlib.nullcontext() if use_adapter else self.model.disable_adapter()
        # FIX (Hark v3): repetition_penalty 1.22 + no_repeat_ngram_size 3 मॉडल को समानार्थी शब्दों की झड़ी में धकेलते थे
        def _gen(sample=True):
            with torch.inference_mode(), ctx:
                return self.model.generate(
                    input_ids=inputs,
                    attention_mask=enc["attention_mask"],
                    max_new_tokens=max_tokens,
                    temperature=0.1,
                    top_p=0.88,
                    repetition_penalty=1.1,
                    no_repeat_ngram_size=0,
                    do_sample=sample,
                    pad_token_id=self.tokenizer.pad_token_id,
                    eos_token_id=eos_ids,
                    suppress_tokens=[sot_id] if sot_id is not None else None,
                    stop_strings=["<end_of_turn>", "\nmodel"],
                    tokenizer=self.tokenizer
                )

        def _decode(out):
            r = self.tokenizer.decode(out[0][inputs.shape[-1]:], skip_special_tokens=True)
            for _s in ("<end_of_turn>", "\nmodel", "<start_of_turn>"):
                r = r.split(_s)[0]
            return r.strip()

        if _is_formula:
            max_tokens = max(max_tokens, 420)
            outputs = _gen(False)
            retried = False
        else:
            outputs = _gen(True)
            retried = False
            if reply_is_degenerate(_decode(outputs)):
                retried = True
                outputs = _gen(False)   # एक बार greedy दोबारा

        raw_reply = _decode(outputs)
        if _is_formula:
            final_reply = raw_reply.strip()
            if any(flag in message.lower() for flag in getattr(self.rules, "RED_FLAG_KEYWORDS", [])):
                final_reply = self.rules.EMERGENCY_ALERTS.get(detected_lang, self.rules.EMERGENCY_ALERTS["English"]) + final_reply
            _footer = self.rules.SAFETY_FOOTERS.get(detected_lang, self.rules.SAFETY_FOOTERS["English"])
            if "⚠️" not in final_reply:
                final_reply += _footer
        else:
            final_reply = self.rules.enforce_post_rules(message, raw_reply, language=detected_lang)
        final_reply, _blocked = hark_guardrail(message, final_reply, detected_lang)
        # Hark v3: खाली/अधूरा मुख्य भाग हो तो खाली heading न दिखाएँ
        final_reply = _re.sub(r"(#{2,}\s*[^#\n]{1,60}\s*#{2,})\s*(?=\n\s*(⚠️|Pathya|पथ्य|$))", "", final_reply)
        final_reply = _re.sub(r"\n{3,}", "\n\n", final_reply).strip()

        return {
            "reply": final_reply,
            "detected_language": detected_lang,
            "source": "ai_vaidya_model",
            "engine": f"Modal T4 GPU + {active_adapter_name} (LoRA) + PranaVaidyaRuleEngine v4.2 + Guardrail v3",
            **({"adapter_info": self.adapter_info, "blocked_lines": _blocked, "retried": retried, "raw_reply": raw_reply, "raw_full": self.tokenizer.decode(outputs[0][inputs.shape[-1]:], skip_special_tokens=False)} if item.get("debug") else {})
        }
