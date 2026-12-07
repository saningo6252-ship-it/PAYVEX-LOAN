# Payvex Loan (Worldwide)

Global loan application flow and isolated Admin Dashboard built in Flutter.

## Key Rules Implemented
- **Sign-Up:** Users create an account using **Name** and **Phone Number** only.
- **No Pre-Approval Verification:** Users are not marked verified before submitting and receiving admin approval. Once approved in the Admin Dashboard, their status becomes **Approved**.
- **5-Step Loan Flow (English Only):**
  - **Page 1:** Personal & Contact Details (no **Next** button on Page 1; advances once required fields are complete).
  - **Page 2:** Employment, Income & Emergency Contact (**Next** stays disabled until all required fields are filled).
  - **Page 3:** Loan Amount (up to **$500** max) & Active Bank Account (**Next** stays disabled until amount `<= $500` and required bank fields are filled).
  - **Page 4:** ID & Selfie Verification (**Next** stays disabled until ID type and required ID/selfie uploads are provided).
  - **Page 5:** Loan Agreement & 4-Digit PIN (**Submit** stays disabled until agreement is checked and all 4 PIN digits are entered; no separate Review page).
- **Admin Dashboard:** Restricted to **Meshack** (`0794 363801`). Displays isolated per-applicant records with no mixing and updates status to **Approved** when approved.
