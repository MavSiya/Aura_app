from pydantic import BaseModel, Field


class UserCreate(BaseModel):
    display_name: str | None = Field(default=None, max_length=200)
    timezone: str = Field(default="UTC", max_length=64)


class UserCreated(BaseModel):
    user_id: str


class MeUpdate(BaseModel):
    display_name: str | None = Field(default=None, max_length=200)
    timezone: str | None = Field(default=None, max_length=64)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
    profile: dict | None = None


class Me(BaseModel):
    user_id: str
    display_name: str | None
    timezone: str
    has_location: bool
    profile: dict
