\# SPA Salon



SPA Salon — веб-приложение для записи на спа-процедуры и управления заявками.



\- Клиент выбирает процедуры из каталога, оформляет заявку и следит за её статусом.

\- Менеджер редактирует каталог, назначает мастеров и обновляет статусы заявок.

\- Мастер просматривает свои записи и текущую загрузку.



При назначении заявки приложение проверяет пересечение записей по времени и лимит активных заявок мастера.



\## Технологии



Java 21, Spring Boot, Spring Security, PostgreSQL, Flyway, Maven, HTML, CSS и JavaScript.



\## Локальный запуск



Понадобятся JDK 21, Maven и запущенный PostgreSQL. Создайте базу `spa\_salon`:



```sql

CREATE DATABASE spa\_salon;

```



По умолчанию приложение подключается к `localhost:5432` от имени `postgres`. При необходимости параметры подключения можно задать через `SPA\_DB\_URL` и `SPA\_DB\_USER`.



Из корня проекта выполните в PowerShell:



```powershell

$env:SPA\_DB\_PASSWORD = \[System.Net.NetworkCredential]::new("", (Read-Host "Пароль PostgreSQL" -AsSecureString)).Password

$env:SPA\_DEMO = "true"

mvn clean package

java -jar .\\target\\spa-manager-1.0.0.jar

```



Flyway создаст таблицы при первом запуске. Интерфейс доступен по адресу http://localhost:8080.



Также можно запустить проект командой `docker compose up --build`.



\## Демонстрационные аккаунты



При `SPA\_DEMO=true` в пустой базе создаются тестовые аккаунты:



| Роль | Email |

| --- | --- |

| Клиент | `client@spa.test` |

| Менеджер | `manager@spa.test` |

| Мастер | `master@spa.test` |



Пароль для всех тестовых аккаунтов — `SpaDemo2026!`.



\## Проверка



Скрипт `verification/smoke.py` проверяет вход, права ролей, работу каталога, назначение мастера и переходы между статусами. Запускайте его на отдельной демонстрационной базе, так как он создаёт тестовые записи.



```powershell

py .\\verification\\smoke.py

```
Для запуска через скрипт
Unblock-File .\Start-SpaSalon.ps1
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\Start-SpaSalon.ps1 -Database spa_salon_test
