import random
import requests

sub = "surendragrover--pranavaidya-gpu-server-pranavaidyagpu-consult"
url = f"https://{sub}.us-east." + ".".join(["modal", "run"])

QUESTION_BANK = {
    "Hindi": [
        "पुरानी कब्ज और पेट फूलने (आध्मान) का सुरक्षित आयुर्वेदिक उपचार व पथ्य बताएं।",
        "अनिद्रा (नींद न आना) और मानसिक तनाव के लिए शास्त्रीय आयुर्वेदिक उपाय लिखें।",
        "घुटनों और जोड़ों के दर्द (संधिवात) के लिए प्रभावी आयुर्वेदिक औषधि और परहेज़ बताएं।",
        "कमज़ोर पाचन शक्ति (मंदाग्नि) और भूख न लगने का घरेलू व शास्त्रीय उपाय बताएं।"
    ],
    "Sanskrit": [
        "अनिद्रायाः मानसिकतनावस्य च शमनार्थम् आयुर्वेदिक-चिकित्सां लिखन्तु।",
        "मन्दाग्नेः अजीर्णस्य च निवारणार्थम् आयुर्वेदिक-उपचारं पथ्यापथ्यं च वदन्तु।",
        "सन्धिवातस्य (जानुशूलस्य) शास्त्रीयम् आयुर्वेदिक-उपचारं लिखन्तु।"
    ],
    "English": [
        "What are the authentic Ayurvedic remedies and diet for chronic constipation and bloating?",
        "Suggest classical Ayurvedic herbs and lifestyle routines for insomnia and mental stress.",
        "Provide holistic Ayurvedic management and diet for joint pain (Sandhivata)."
    ],
    "Urdu": [
        "پرانی قبض اور پیٹ پھولنے کا محفوظ آیورویدک علاج اور پرہیز بتائیں۔",
        "نیند نہ آنے (بے خوابی) اور ذہنی تناؤ کے لیے آیورویدک نسخہ لکھیں۔"
    ]
}

for lang, q_list in QUESTION_BANK.items():
    q = random.choice(q_list)
    r = requests.post(url, json={"message": q, "language": "Auto"}).json()
    print(f"\n================ {lang} | सवाल: {q} ================\n")
    print(r.get("reply", r))
