from fastapi import APIRouter, Request

from app.schemas.forecast import Health

router = APIRouter(tags=["health"])


@router.get("/health", response_model=Health)
def health(request: Request):
    lm = request.app.state.model
    return Health(status="ok" if lm else "degraded", model_loaded=lm is not None,
                  model_sha=lm.sha256 if lm else None, model_version=lm.version if lm else None)
