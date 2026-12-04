ARG HYRAX_IMAGE_VERSION=hyrax-v5.2.1
# 9.11 removed in-process Tika; unpin once samvera/hyku#3379 lands
ARG SOLR_VERSION=9.10
ARG NGINX_VERSION=1.31.9-alpine
FROM ghcr.io/samvera/hyrax/hyrax-base:$HYRAX_IMAGE_VERSION AS hyku-web

USER root
RUN git config --system --add safe.directory \*
ENV PATH="/app/samvera/bin:${PATH}"

USER app
ENV LD_PRELOAD=/usr/lib/libjemalloc.so.2
ENV MALLOC_CONF='dirty_decay_ms:1000,narenas:2,background_thread:true'

ENV TESSDATA_PREFIX=/app/samvera/tessdata
ADD --chmod=755 https://raw.githubusercontent.com/tesseract-ocr/tessdata_best/main/eng.traineddata /app/samvera/tessdata/eng_best.traineddata

USER root
RUN cp -r /usr/share/tesseract-ocr/5/tessdata/configs /app/samvera/tessdata/configs
USER app

############### KNAPSACK SPECIFIC CODE ###################
# This means bundler inject looks at /app/samvera/.bundler.d for overrides
ENV HOME=/app/samvera
# This is specifically NOT $APP_PATH but the parent directory
COPY --chown=1001:101 . /app/samvera
ENV BUNDLE_LOCAL__HYKU_KNAPSACK=/app/samvera
ENV BUNDLE_DISABLE_LOCAL_BRANCH_CHECK=true
RUN bundle install --jobs "$(nproc)"
############## END KNAPSACK SPECIFIC CODE ################

RUN RAILS_ENV=production SECRET_KEY_BASE=$(bin/rails secret) DB_ADAPTER=nulldb DB_URL='postgresql://fake' bundle exec rails assets:precompile && yarn install
CMD ["./bin/web"]

FROM hyku-web AS hyku-worker
CMD ["./bin/worker"]

FROM solr:${SOLR_VERSION} AS hyku-solr
# Hyku's configset needs <lib> loading and Caffeine caches on Solr 9; Solr 8.3+ accepts these too.
ENV SOLR_USER="solr" \
    SOLR_GROUP="solr" \
    SOLR_OPTS="-Dsolr.config.lib.enabled=true -Dsolr.filterCache.class=solr.CaffeineCache -Dsolr.queryResultCache.class=solr.CaffeineCache -Dsolr.documentCache.class=solr.CaffeineCache"
USER root
COPY --chown=solr:solr hyrax-webapp/solr/security.json /var/solr/data/security.json
COPY --chown=solr:solr hyrax-webapp/solr/conf /opt/solr/server/solr/configsets/hyku/conf
USER $SOLR_USER

FROM nginx/nginx-unprivileged:$NGINX_VERSION AS hyku-nginx
COPY --chown=101:101 --from=hyku-web /app/samvera/hyrax-webapp/public/assets /app/samvera/hyrax-webapp/public/assets
COPY --chown=101:101 --from=hyku-web /app/samvera/hyrax-webapp/public/pdf.js /app/samvera/hyrax-webapp/public/pdf.js
COPY --chown=101:101 --from=hyku-web /app/samvera/hyrax-webapp/public/uv /app/samvera/hyrax-webapp/public/uv
