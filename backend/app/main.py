import os
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from app.database import engine, Base
from app import models  # noqa: F401  (registers the tables)
from app.routers import auth_routes, sentiment_routes, data_routes, reviews_routes

Base.metadata.create_all(bind=engine)

app = FastAPI(title="Venue Vendor Finder API")

# 1. CORS Middleware para makatawag ang Flutter web app
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # okay for development; restrict before deployment
    allow_methods=["*"],
    allow_headers=["*"],
)

# 2. Mount Static Files para sa Venues ug Vendors Pictures
# backend/app -> backend/static
BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STATIC_DIR = os.path.join(BASE_DIR, "static")

# Sigurohon nga ma-mount ang static folder
if os.path.exists(STATIC_DIR):
    app.mount("/static", StaticFiles(directory=STATIC_DIR), name="static")

# 3. API Routers
app.include_router(auth_routes.router)
app.include_router(sentiment_routes.router)
app.include_router(data_routes.router)
app.include_router(reviews_routes.router)


@app.get("/")
def root():
    return {"status": "ok"}