# Python version must match model/summary.json (joblib compatibility).
FROM python:3.14.3-slim
WORKDIR /srv
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 OMP_NUM_THREADS=1
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app ./app
COPY model ./model
COPY scripts ./scripts
EXPOSE 8000
# Single worker on purpose: ForecastCache is process-local (see SERVER_DESIGN.md).
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--workers", "1"]
