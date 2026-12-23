FROM python:3.11-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app ./app
RUN mkdir -p /data && chown 10001:10001 /data
USER 10001:10001
ENV APP_ENV=production STUDY_CREATION_DB_PATH=/data/study-creation.sqlite3 PORT=8000 PYTHONUNBUFFERED=1
VOLUME ["/data"]
EXPOSE 8000
CMD ["sh", "-c", "exec uvicorn app.main:app --host 0.0.0.0 --port \"$PORT\""]
