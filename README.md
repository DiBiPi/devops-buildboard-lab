# DevOps Buildboard Lab

Учебный проект для DevOps-портфолио. Небольшой Python API показывает статусы вымышленных сборок игры. Данные хранятся в PostgreSQL. GitHub Actions проверяет API, поднимает базу из резервной копии и доставляет проверенный образ в GitHub Container Registry (GHCR).

```mermaid
flowchart LR
    Client["Клиент"] --> API["Python API"]
    API --> DB["PostgreSQL"]
    DB --> Dump["Дамп через pg_dump"]
    Dump --> Drill["Отдельная база через pg_restore"]
    CI["GitHub Actions"] --> API
    CI --> Drill
    CI --> GHCR["GHCR · образ с тегом SHA"]
```

## Запуск

Нужны Git и Docker с Compose v2. На Windows проще всего запустить Docker Desktop с Linux-контейнерами и выполнять команды ниже в PowerShell. Python, PostgreSQL и их зависимости входят в контейнеры.

```powershell
docker compose up --build --wait
Invoke-RestMethod http://127.0.0.1:8080/healthz
Invoke-RestMethod http://127.0.0.1:8080/readyz
(Invoke-RestMethod http://127.0.0.1:8080/builds).builds
```

- `/healthz` проверяет, отвечает ли процесс API.
- `/readyz` проверяет, доступна ли таблица сборок. При проблеме API отвечает HTTP 503.
- `/builds` возвращает две демонстрационные сборки. Во внешний интерфейс опубликован только HTTP-порт на localhost. Клиент API обращается к PostgreSQL по имени сервиса `db`.

`docker compose down` остановит контейнеры. Том `db-data` сохранится. SQL из `db/init.sql` отрабатывает при первом запуске с пустым томом. Данные вымышлены. Пароль и общая роль PostgreSQL служат для локальной демонстрации. В рабочем сервисе я бы отделил роль API с доступом на чтение от роли резервного копирования и восстановления.

## Резервное копирование и восстановление

Из корня репозитория после запуска Compose:

```powershell
$dump = docker compose exec -T db sh /lab/backup.sh
if ($LASTEXITCODE -ne 0) { throw 'Backup failed' }
docker compose exec -T db sh /lab/restore.sh $dump restore_drill
docker compose exec -T db psql -U buildboard -d restore_drill -c "SELECT * FROM builds ORDER BY build_id;"
```

Дамп в формате PostgreSQL custom остаётся в локальной папке `backups/`. Скрипт сначала пишет во временный файл, проверяет читаемость архива и затем переименовывает его. Саму возможность восстановления проверяет `pg_restore`. Он выполняется одной транзакцией в новой базе с префиксом `restore_`. Если имя уже занято, операция останавливается. Для повторной демонстрации можно указать новое имя, например `restore_drill_2`.

На Linux и macOS те же команды работают с `dump=$(docker compose exec -T db sh /lab/backup.sh)` и передачей `"$dump"` вместо PowerShell-переменной. На обеих платформах бинарный дамп создаётся внутри контейнера. Терминал получает только имя файла.

## Что запускается в GitHub Actions

1. На pull request и push в `main` CI собирает контейнеры, ждёт готовности PostgreSQL и проверяет HTTP-ответы.
2. CI добавляет контрольную запись, делает дамп и удаляет запись из исходной тестовой базы. Затем восстанавливает дамп в отдельную базу. Проверка проходит только при отсутствии записи в источнике и её наличии в восстановленной базе.
3. После проверок коммита в `main` CI передаёт тот же образ следующему заданию. Задание доставки публикует его в GHCR с тегом полного SHA коммита. У него отдельное право `packages: write`. Pull request проходит только проверки.
4. Журнал запуска находится во вкладке **Actions**, адрес опубликованного образа — в итогах задания **deliver**. Это доставка образа в реестр. Для запуска на сервере понадобится отдельный шаг развёртывания. Видимость пакета GHCR настраивается отдельно от видимости репозитория.

Для демонстрации с опубликованным образом скопируйте его ссылку с тегом SHA из журнала. После входа в GHCR, если пакет закрытый:

```powershell
$env:APP_IMAGE = 'ghcr.io/OWNER/devops-buildboard-lab:COMMIT_SHA'
docker compose pull app
docker compose up --no-build --wait
```


## Справка

[PostgreSQL pg_dump](https://www.postgresql.org/docs/17/app-pgdump.html) · [PostgreSQL pg_restore](https://www.postgresql.org/docs/17/app-pgrestore.html) · [GitHub Actions и публикация Docker-образов](https://docs.github.com/en/actions/tutorials/publish-packages/publish-docker-images)
