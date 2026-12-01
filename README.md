# Venue Vendor Finder System for Caraga Region

![Flutter](https://img.shields.io/badge/Flutter-Frontend-02569B)
![Dart](https://img.shields.io/badge/Dart-Language-0175C2)
![Python](https://img.shields.io/badge/Python-Backend-3776AB)
![FastAPI](https://img.shields.io/badge/FastAPI-REST_API-009688)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-Database-4169E1)
![PyTorch](https://img.shields.io/badge/PyTorch-Machine_Learning-EE4C2C)

## Project Overview

The Venue Vendor Finder System for Caraga Region is a mobile
and web application designed to help users discover event
venues and vendors across the Caraga Region, Philippines.

The system provides an interactive map, searchable business
directories, establishment information, user reviews, and
multilingual sentiment analysis to support informed
decision-making when selecting event venues and vendors.

It also allows local business owners to submit their
establishments for administrator approval, providing an
opportunity to increase their digital visibility.

This project was developed as a final project for IT 120
at Caraga State University - Cabadbaran Campus.

## Project Objectives

- Provide a centralized directory of event venues and vendors.
- Improve the accessibility of local business information.
- Display establishment locations through an interactive map.
- Analyze customer feedback using multilingual sentiment analysis.
- Provide an analytics dashboard for review interpretation.
- Allow business submissions through an administrator approval process.
- Implement authentication and account protection mechanisms.

## Key Features

### User Features

- Account registration with email OTP verification
- Login with CAPTCHA verification
- Password recovery through OTP or security questions
- Interactive map with establishment markers
- Searchable vendor and venue directories
- Category filtering
- Establishment details and contact information
- Image viewing
- Review submission with star ratings
- Multilingual sentiment analysis
- Sentiment analytics dashboard
- Dynamic backend server configuration

### Business Submission Features

- Add new vendor or venue listings
- Upload establishment photographs
- Pin exact locations through an interactive map
- Submit business descriptions and contact information
- Receive approval or rejection notifications through email

### Administrator Features

- View pending establishment submissions
- Approve or reject submissions
- Enable or disable existing listings
- Delete establishment records
- Manage vendor and venue information
- Control the visibility of public listings

## Technologies Used

| Component | Technology |
|---|---|
| Frontend | Flutter |
| Frontend Language | Dart |
| Backend Language | Python |
| Backend Framework | FastAPI |
| Database | PostgreSQL |
| Database Management | pgAdmin |
| Object-Relational Mapping | SQLAlchemy |
| Data Validation | Pydantic |
| Machine Learning | PyTorch |
| NLP Framework | Hugging Face Transformers |
| Sentiment Model | XLM-RoBERTa |
| Authentication | JSON Web Token (JWT) |
| Email Service | Gmail SMTP |
| Mapping | Flutter Map, CARTO, OpenStreetMap |
| Version Control | Git and GitHub |

## System Architecture

The system follows a client-server architecture.

```mermaid
flowchart TD
    A[Flutter Mobile Application] --> C[FastAPI Backend]
    B[Flutter Web Application] --> C
    C --> D[Authentication Routes]
    C --> E[Data Management Routes]
    C --> F[Review Routes]
    C --> G[Sentiment Routes]
    D --> H[(PostgreSQL Database)]
    E --> H
    F --> H
    F --> I[Fine-tuned XLM-RoBERTa]
    G --> I
    E --> J[Local Image Storage]
    D --> K[Gmail SMTP]
    E --> K
```

The Flutter frontend communicates with the FastAPI backend
through REST API endpoints using HTTP requests and JSON responses.

PostgreSQL provides persistent data storage, while the
fine-tuned sentiment model processes customer review text.

## Dataset Information

The initial datasets are stored in structured JSON files
and imported into PostgreSQL using a Python database
seeding script.

| Dataset | Initial Records |
|---|---:|
| Vendors | 119 |
| Venues | 70 |
| Reviews | 909 |
| Total Establishments | 189 |

The initial establishment dataset covers six cities:

- Cabadbaran City
- Butuan City
- Bayugan City
- Surigao City
- Tandag City
- Bislig City

The number of database records may increase as users submit
new reviews and establishments.

### Database Integration

The initial JSON records are imported using `seed_data.py`.

The script parses the JSON files, maps their attributes to
SQLAlchemy models, and inserts the records into PostgreSQL.

### Image Management

The initial implementation used external image URLs.
However, some URLs expired or became unavailable.

To address this issue, replacement images were stored
locally in the backend's static directories.

The images were associated with establishment records
using their unique vendor or venue IDs.

The `update_image_urls.py` utility was used to automate
image-to-record matching.

## Machine Learning and Sentiment Analysis

The system integrates a fine-tuned multilingual
XLM-RoBERTa model for sentiment classification.

### Base Model

`cardiffnlp/twitter-xlm-roberta-base-sentiment`

### Fine-tuning Dataset

`ccosme/FiReCS`

### Supported Review Languages

- English
- Filipino / Tagalog
- Cebuano / Bisaya
- Mixed-language reviews

The model classifies reviews into three sentiment categories:

- Positive
- Neutral
- Negative

### Sentiment Processing Flow

```mermaid
flowchart TD
    A[User Review] --> B[Text Tokenization]
    B --> C[Fine-tuned XLM-RoBERTa]
    C --> D[Softmax Probability Scores]
    D --> E[Predicted Sentiment]
    E --> F[Confidence Score]
    F --> G[(PostgreSQL Database)]
    G --> H[Analytics Dashboard]
```

### Training Configuration

| Parameter | Default Configuration |
|---|---|
| Learning Method | Supervised Fine-tuning |
| Epochs | 2 |
| Batch Size | 8 |
| Learning Rate | 2e-5 |
| Maximum Token Length | 128 |
| Weight Decay | 0.01 |

### Model Evaluation Results

The following results were recorded using the official
FiReCS test dataset containing 3,147 samples.

| Evaluation Metric | Result |
|---|---:|
| Accuracy | 84.87% |
| Macro F1-score | 84.94% |
| Positive F1-score | 90.05% |
| Neutral F1-score | 78.30% |
| Negative F1-score | 86.46% |

Additional domain-specific evaluation datasets include:

| Evaluation Dataset | Samples |
|---|---:|
| Vendor Reviews | 560 |
| Venue Reviews | 349 |
| Total | 909 |

These domain-specific evaluation records correspond to
the initial review collection and are separate from
the FiReCS fine-tuning dataset.

The model may produce incorrect predictions, particularly
for ambiguous, sarcastic, or mixed-sentiment reviews.

## Security Implementation

The system implements the following security mechanisms:

| Security Feature | Implementation |
|---|---|
| Password Hashing | PBKDF2-HMAC-SHA256 |
| Hashing Iterations | 600,000 |
| Authentication | JWT using HS256 |
| Email Verification | Six-digit OTP |
| OTP Validity | 10 minutes |
| CAPTCHA Validity | 5 minutes |
| Password Recovery | OTP and security questions |
| Account Protection | Progressive login lockout |
| IP Protection | Temporary IP blocking |
| Authorization | Role-based administrator access |
| Data Validation | Pydantic schemas |
| Listing Protection | Administrator approval |

The application also implements client-side inactivity logout.

Sensitive credentials are stored in environment variables
and must not be committed to the repository.

The current implementation is an academic prototype and
has not undergone a comprehensive production security audit.

## API Endpoints

### Authentication

| Method | Endpoint | Description |
|---|---|---|
| GET | /auth/captcha | Generate CAPTCHA |
| POST | /auth/send-otp | Send registration OTP |
| POST | /auth/verify-otp-and-register | Verify OTP and register |
| POST | /auth/login | Authenticate user |
| GET | /auth/me | Retrieve authenticated profile |
| POST | /auth/send-reset-otp | Send password reset OTP |
| POST | /auth/reset-password | Reset password |

### Venue and Vendor Management

| Method | Endpoint | Description |
|---|---|---|
| GET | /vendors | Retrieve vendors |
| GET | /venues | Retrieve venues |
| GET | /vendors/{vendor_id} | Retrieve vendor details |
| GET | /venues/{venue_id} | Retrieve venue details |
| POST | /vendors | Submit a vendor |
| POST | /venues | Submit a venue |
| POST | /upload-image | Upload an image |

### Reviews and Sentiment Analysis

| Method | Endpoint | Description |
|---|---|---|
| GET | /reviews | Retrieve establishment reviews |
| POST | /reviews | Submit and analyze a review |
| GET | /reviews/all | Retrieve reviews for analytics |
| POST | /sentiment | Analyze a single text |
| POST | /sentiment/batch | Analyze multiple texts |

### Administrator Operations

| Method | Endpoint | Description |
|---|---|---|
| GET | /admin/submissions | Retrieve submissions |
| PATCH | /admin/submissions/{entity_type}/{entity_id}/decision | Approve or reject |
| PATCH | /admin/vendors/{vendor_id}/toggle | Enable or disable vendor |
| PATCH | /admin/venues/{venue_id}/toggle | Enable or disable venue |
| DELETE | /admin/vendors/{vendor_id} | Delete vendor |
| DELETE | /admin/venues/{venue_id} | Delete venue |

Full interactive API documentation is available through
FastAPI Swagger UI when the backend is running.

## Project Structure

```text
venue_vendor_finder/
|
|-- android/
|-- assets/
|   |-- vendors.json
|   |-- venues.json
|   |-- reviews.json
|   |-- logo.jpeg
|
|-- backend/
|   |-- app/
|   |   |-- routers/
|   |   |   |-- auth_routes.py
|   |   |   |-- data_routes.py
|   |   |   |-- reviews_routes.py
|   |   |   |-- sentiment_routes.py
|   |   |-- main.py
|   |   |-- auth.py
|   |   |-- database.py
|   |   |-- models.py
|   |   |-- schemas.py
|   |   |-- sentiment.py
|   |
|   |-- models/
|   |   |-- sentiment_finetuned/
|   |
|   |-- static/
|   |   |-- vendors/
|   |   |-- venues/
|   |
|   |-- seed_data.py
|   |-- train_sentiment.py
|   |-- evaluate_model.py
|   |-- test_sentiment.py
|   |-- precompute_predictions.py
|   |-- update_image_urls.py
|
|-- lib/
|   |-- core/
|   |-- features/
|   |-- main.dart
|
|-- web/
|-- pubspec.yaml
|-- pubspec.lock
|-- .gitignore
|-- README.md
```

## Installation and Setup

### Prerequisites

- Flutter SDK
- Dart SDK
- Python
- PostgreSQL
- Android SDK
- Git
- Visual Studio Code or Android Studio

### 1. Install Flutter Dependencies

Open a terminal inside the project root directory.

```bash
flutter pub get
```

### 2. Configure the Python Backend

Open a separate terminal.

```bash
cd backend
python -m venv venv
```

Activate the virtual environment on Windows:

```cmd
venv\Scripts\activate
```

Install the backend dependencies using the project's
requirements file.

```bash
pip install -r requirements.txt
```

### 3. Configure Environment Variables

Create a `.env` file inside the backend directory.

Example configuration:

```env
DATABASE_URL=postgresql://YOUR_USERNAME:YOUR_PASSWORD@localhost:5432/YOUR_DATABASE
SECRET_KEY=YOUR_RANDOM_SECRET_KEY

SMTP_SERVER=smtp.gmail.com
SMTP_PORT=587
SMTP_USER=YOUR_EMAIL
SMTP_PASSWORD=YOUR_GMAIL_APP_PASSWORD
```

Replace the placeholders with your own local configuration.

Never upload actual passwords, secret keys, or Gmail app
passwords to GitHub.

### 4. Initialize the Database

Create an empty PostgreSQL database and configure its
connection URL in the `.env` file.

From the backend directory, run:

```bash
python seed_data.py
```

WARNING: The current seeding script deletes existing vendor,
venue, and review records before importing the initial
datasets. Use it only for initial setup or an intentional
database reset after creating a backup.

### 5. Prepare the Sentiment Model

The fine-tuned model and tokenizer files must be available
inside:

```text
backend/models/sentiment_finetuned/
```

Obtain the trained model weights from the project team
if they are not included in the repository.

Alternatively, reproduce the fine-tuning process using:

```bash
python train_sentiment.py
```

Model training requires the necessary dependencies,
dataset access, and sufficient computing resources.

### 6. Start the Backend Server

From the backend directory:

```bash
python -m uvicorn app.main:app --host 0.0.0.0 --port 8000
```

Backend server:

http://127.0.0.1:8000

Swagger API documentation:

http://127.0.0.1:8000/docs

### 7. Run the Flutter Web Application

From the project root directory:

```bash
flutter run -d chrome
```

To use locally available Flutter Web renderer resources:

```bash
flutter run -d chrome --no-web-resources-cdn
```

### 8. Build the Android Application

```bash
flutter build apk --release
```

The generated APK is located at:

```text
build/app/outputs/flutter-apk/app-release.apk
```

### 9. Connect the Mobile Application

1. Connect the Android device and backend computer
   to the same accessible local network.
2. Start PostgreSQL and the FastAPI backend.
3. Open the application's server connection settings.
4. Enter the backend computer's local IPv4 address.
5. Set the server port to 8000.
6. Test the server connection.
7. Save the configuration.

The dynamic server configuration allows users to update
the backend address without rebuilding the Android APK.

## Network Requirements and Limitations

- Core application functionality requires access to the
  locally hosted backend server.
- The local database and sentiment model can operate
  without internet access when the required files and
  dependencies are available.
- Email OTP and email notifications require internet access.
- Online map tiles require internet connectivity unless
  already cached.
- Flutter Web may require external rendering or font
  resources unless configured for local loading.
- The current dataset covers selected cities in Caraga
  rather than every municipality.
- Some establishments have incomplete contact information.
- The sentiment model is not guaranteed to classify
  every review correctly.
- The system is an establishment discovery platform,
  not an integrated booking or payment platform.

## Future Enhancements

- Expand geographical and business category coverage.
- Improve establishment information verification.
- Expand multilingual sentiment evaluation datasets.
- Improve offline mapping capabilities.
- Deploy the backend to a publicly accessible server.
- Strengthen production security and session management.

## Contributors

| Name | GitHub Username | Contribution |
|---|---|---|
| Member 1 | To be added | To be added |
| Member 2 | To be added | To be added |
| Member 3 | To be added | To be added |

## Academic Information

**Institution:** Caraga State University - Cabadbaran Campus

**Program:** Bachelor of Science in Information Technology

**Subject:** IT 120

**Project:** Final Project

## Acknowledgments

The developers acknowledge the open-source technologies,
datasets, frameworks, and mapping services used in
the development of this academic project.

- Flutter
- FastAPI
- PostgreSQL
- Hugging Face Transformers
- CardiffNLP
- FiReCS Dataset
- PyTorch
- OpenStreetMap
- CARTO

## Disclaimer

This system was developed for academic purposes.
Establishment information, prices, availability, and
AI-generated sentiment predictions should be independently
verified when used for actual event planning.