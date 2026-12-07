# Zumba Dancer Portfolio (`@juliet__japoo`)

Complete full-stack dancer portfolio with a 240-frame smooth scroll animation, Instagram Reels showcase, two-step session booking flow, backend API, and persistent database.

## Project Structure
- `index.html` — Main portfolio website with scroll-driven animation, services, process steps, Instagram Reels (`Works`), social gallery, and WhatsApp contact form.
- `booking.html` — Session booking page (Date, Timing slot, Goal, Notes).
- `booking-confirmed.html` — Booking confirmation ticket page with Booking Number & WhatsApp link.
- `frames/` — 240 extracted JPEG dance frames (`frame_0000.jpg` – `frame_0239.jpg`).
- `polaroid1.jpg` – `polaroid3.jpg`, `thumb1.jpg` – `thumb3.jpg`, `social-collage.jpg` — Portfolio & Reel thumbnails.
- `server.ps1` — Zero-dependency Windows PowerShell backend + static server (`http://localhost:8000/`).
- `server.js` & `package.json` — Zero-dependency Node.js backend + static server (`npm start`).
- `data/database.json` — Persistent JSON database storing `bookings` and `contacts`.
- `schema.sql` — SQL table schema for `bookings` and `contacts`.

## Run Locally (Frontend + Backend + Database)
### Option 1: Windows PowerShell (Built-in, zero installs required)
```powershell
cd "D:\dance 1\image"
powershell -ExecutionPolicy Bypass -File .\server.ps1
```
Open **http://localhost:8000/**.

### Option 2: Node.js
```bash
npm start
```
Open **http://localhost:8000/**.

## API Endpoints
- `GET /api/bookings` — List all saved bookings (or `GET /api/bookings?num=4827` for one booking)
- `POST /api/bookings` — Create and save a booking (`{ date, time, goal, notes }`)
- `GET /api/contacts` — List all contact inquiries
- `POST /api/contacts` — Save a contact inquiry (`{ name, phone, service, message }`)

## Push Everything to GitHub (Important!)
GitHub's web **Upload files** button limits uploads to 100 files at a time, which skips `frames/` (240 frames) and causes the animation not to appear. Use `git` to push all files cleanly:

```powershell
cd "D:\dance 1\image"
git init
git branch -M main
git add .
git commit -m "Complete dancer portfolio with animation, booking flow, backend and database"
git remote add origin https://github.com/snehakrish0123456789-boop/dancerportfolio.git
git push -u origin main
```

Then enable **Settings → Pages → Deploy from a branch (`main` / `/ (root)`)** on GitHub to view the live static site.
