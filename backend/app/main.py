import os

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from app.database import engine, Base
from app import models
from app.routers import (
    auth_routes,
    sentiment_routes,
    data_routes,
    reviews_routes,
)

Base.metadata.create_all(bind=engine)

app = FastAPI(title="Venue Vendor Finder API")

# CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

# Static images
BASE_DIR = os.path.dirname(
    os.path.dirname(os.path.abspath(__file__))
)

STATIC_DIR = os.path.join(BASE_DIR, "static")

os.makedirs(STATIC_DIR, exist_ok=True)

app.mount(
    "/static",
    StaticFiles(directory=STATIC_DIR),
    name="static",
)

# Register ALL API routes
app.include_router(auth_routes.router)
app.include_router(sentiment_routes.router)
app.include_router(data_routes.router)
app.include_router(reviews_routes.router)


@app.get("/")
def root():
    return {"status": "ok"}