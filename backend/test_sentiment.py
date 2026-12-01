from transformers import pipeline

MODEL = "cardiffnlp/twitter-xlm-roberta-base-sentiment"
classifier = pipeline("sentiment-analysis", model=MODEL)

samples = [
    "Maayo kaayo ang pagkaon dinhi, balik gyud ko!",
    "Mabagal ang serbisyo, dili na ko mobalik.",
    "The venue was clean and the staff were friendly.",
    "Okay lang ang lugar, wala namang espesyal.",
]

for text in samples:
    result = classifier(text)[0]
    print(f"{result['label']:>10}  {result['score']:.2f}  |  {text}")