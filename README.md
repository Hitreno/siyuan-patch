# SiYuan Patch — сборки Hitreno

[Скачать APK и DMG](https://github.com/Hitreno/siyuan-patch/releases) · [GitHub Actions](https://github.com/Hitreno/siyuan-patch/actions/workflows/build-release.yml) · [Docker Compose](compose.yaml)

- **Android ARM64**: APK с постоянным ключом этого форка. Пакет `org.b3log.siyuan.debug` следует исходному патчу. Для обновления поверх существующего приложения Android требует тот же сертификат; перед заменой чужой сборки экспортируйте данные.
- **macOS ARM64**: DMG с ad-hoc подписью без нотариализации Apple. Проверьте SHA256, скопируйте `SiYuan.app` в `/Applications` и, если Gatekeeper блокирует первый запуск, используйте «Конфиденциальность и безопасность → Всё равно открыть». Не отключайте Gatekeeper целиком. Quick Look может быть ограничен без Apple Team ID.
- **Docker**: один тег версии в `ghcr.io/hitreno/siyuan-patch` для `linux/amd64` и `linux/arm64`.

Скачайте `SHA256SUMS` рядом с APK и DMG и проверьте `shasum -a 256 -c SHA256SUMS`. В `sources.json` указаны точные коммиты SiYuan, Android, патча, workflow, хеши обоих патчей и digest образа.

## Обновления

Workflow ежедневно ищет стабильный релиз, доступный и у [SiYuan](https://github.com/siyuan-note/siyuan/releases), и у [SiYuan Patch](https://github.com/demoshang/siyuan-patch/releases). Для сборки также нужен соответствующий тег в `siyuan-android`. Обновления патча подтягиваются из его стабильных тегов — чужие workflows не копируются и не запускаются. В CI есть контроль путей и точного применения патча, но это не аудит его семантики: просматривайте изменения по ссылке в релизе перед установкой.

Сборку можно запустить вручную в **Actions → Build and publish SiYuan Patch → Run workflow** на `main`. Укажите стабильный тег (например, `v3.8.12`) или оставьте поле пустым для проверки свежей версии. Если патч конфликтует, меняет неожиданные файлы или сборка не проходит проверки, релиз не публикуется. При конфликте проверьте новый патч и при необходимости обновите правила в `.github/scripts/apply-patch.sh`. Уже опубликованный релиз не перезаписывается.

## Восстановление Android-ключа

Владелец должен хранить зашифрованную копию **того же** `debug.jks` (PKCS#12) и его пароль вне Git, например в менеджере паролей. Файл и пароль не выводите в терминал или логи. Alias — `debug`. Для восстановления Secrets из копии:

```bash
set +x
umask 077
repo=Hitreno/siyuan-patch
base64 < /secure/backup/debug.jks | tr -d '\n' | \
  gh secret set KEYSTORE --env android-signing --repo "$repo"
gh secret set KEYSTORE_PASSWORD --env android-signing --repo "$repo" \
  < /secure/backup/password
```

Не генерируйте новый ключ для уже опубликованного APK: это сломает обновление поверх установленной сборки. Environment `android-signing` разрешает только `main`; Gradle не получает этот ключ.

## Dokploy

1. Создайте **Docker Compose** из этого репозитория, ветки `main`, файла `compose.yaml`. Выберите тег `SIYUAN_VERSION` из релиза. Для строгой фиксации укажите `image` с digest из `sources.json`.
2. Задайте длинный `SIYUAN_ACCESS_AUTH_CODE` в переменных окружения Dokploy. По необходимости задайте `PUID`, `PGID` и `TZ`. Том `workspace` хранит данные между развёртываниями; делайте его резервные копии.
3. Добавьте домен и HTTPS через Dokploy, выберите сервис `siyuan` и порт контейнера `6806`. Не публикуйте этот порт напрямую в интернет и не включайте `SIYUAN_ACCESS_AUTH_CODE_BYPASS`.
4. Для MCP используйте `https://<домен>/mcp` через Streamable HTTP с API-токеном SiYuan. MCP имеет административный доступ к рабочему пространству; не делитесь токеном и ограничьте доступ к домену.

См. [документацию патча](memory.md) и исходники [SiYuan](https://github.com/siyuan-note/siyuan), [Android](https://github.com/siyuan-note/siyuan-android) и [SiYuan Patch](https://github.com/demoshang/siyuan-patch).
