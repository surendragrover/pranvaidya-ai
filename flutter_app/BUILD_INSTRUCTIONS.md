# How to Build Windows (.exe) & Android (.apk)

1. Install Flutter SDK on Windows PC and run:
   git clone https://github.com
   cd pranvaidya-ai/flutter_app
2. Initialize platform folders:
   flutter create --platforms=windows,android .
   flutter pub get
3. Build Windows Desktop (.exe):
   flutter build windows --release
4. Build Android Mobile (.apk):
   flutter build apk --release
