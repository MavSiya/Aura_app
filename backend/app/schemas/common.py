from typing import Literal

from pydantic import BaseModel

Binary = Literal[0, 1] | None
TRIGGER_ID_PATTERN = r"^[A-Za-z0-9_-]{1,100}$"


class ErrorResponse(BaseModel):
    code: str
    message: str
