# Car Wars vehicle library server. Build context = the car-wars repo root:
#   docker build -f tools/vehicle_packs/server/Dockerfile -t car-wars-server:local .
# (or `docker compose up -d --build` with docker-compose.yml from this folder).
FROM python:3.12-alpine
WORKDIR /app
RUN pip install --no-cache-dir pillow
COPY game/config/default_tuning.json game/config/tuning_schema.json game/config/
COPY tools/vehicle_packs/build_catalog.py tools/vehicle_packs/build_arena_catalog.py \
     tools/vehicle_packs/render_thumb.py tools/vehicle_packs/
COPY tools/vehicle_packs/server/server.py tools/vehicle_packs/server/admin.py \
     tools/vehicle_packs/server/admin_store.py tools/vehicle_packs/server/admin.html \
     tools/vehicle_packs/server/admin_auth.py tools/vehicle_packs/server/admin_login.html \
     tools/vehicle_packs/server/
ENV DATA_DIR=/data PORT=8765 PYTHONUNBUFFERED=1
VOLUME /data
EXPOSE 8765
USER nobody
CMD ["python3", "/app/tools/vehicle_packs/server/server.py"]
