# Algohire-assignment
# QA Engineer Take-Home Assessment – Algohire Technologies

## Scope & Overview
This repository contains my end-to-end QA assessment covering functional, exploratory, API, and SQL data verification across the **Restful-Booker** hotel/B&B booking ecosystem:
- **Web Application (UI & Admin):** `https://automationintesting.online`
- **REST API:** `https://restful-booker.herokuapp.com`
- **Database Verification:** PostgreSQL dataset executed on `db-fiddle.com` (reference timestamp: `2026-03-01 00:00`)

## Test Environment
- **OS:** Windows 11
- **Browser:** Google Chrome (Latest) with DevTools Network/Console inspection
- **API Client:** Postman Desktop & Newman CLI
- **Automation Stack:** Playwright with TypeScript
- **Testing Dates:** December 5, 2026

## Repository Structure
- `README.md` – Project overview, environment details, walkthrough link, and AI usage disclosure.
- `report/report.pdf` – Comprehensive written report covering Product Understanding (Part 1), Exploratory Testing Logs (Part 2), API Findings (Part 4), Bug Reports (Part 6), and Test Strategy (Part 7).
- `test-cases/test-cases.xlsx` – 35 structured test cases across UI, UX, Functional, Negative/Edge, Integration, and Non-Functional layers, highlighting top 8 automation candidates.
- `api/collection.json` – Exported Postman collection (15+ requests including a 6-step chained workflow) with all auth tokens sanitized.
- `sql/queries.sql` – Required PostgreSQL analytical queries, full data integrity audit, API-to-DB anomaly checks, and severe data bug report.
- `evidence/` – Screenshots, network logs, API payloads, and query outputs mapped to test and bug IDs.
- `automation/` – Automated Playwright test suite covering 3 core scenarios with environment-based configuration.

## Walkthrough Video
- **Video Link:** [Insert your Google Drive or Loom link here – ensure public view access is enabled]

## AI Tools Usage Note
I used Gemini to structure documentation templates, cross-check PostgreSQL date-overlap syntax, and review report clarity. All exploratory sessions, UI/API defect reproductions, Postman assertions, and SQL query outputs were executed and verified manually by me on the live environments and DB-Fiddle.
