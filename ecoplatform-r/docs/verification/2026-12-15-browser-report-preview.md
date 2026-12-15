# Browser report preview and simplified exports — 15 December 2026

The report menu now offers View report in browser through a session-scoped, inline HTML endpoint. The selected saved report context is resolved on each request. Responses disable caching, use the correct content type and remove temporary files on success and failure. PDF, HTML and Word downloads remain available.

Exports contain the main findings, unit associations, every applied correction, affected rows, coverage, follow-up and provenance. Raw evidence appendices and references to removed sections are excluded; complete evidence remains in application history.

Verification used the report, delivery, download-timing, inline Cleaning and guided Cleaning test files: 206 assertions passed, zero failures, errors, test warnings or skips. This includes real PDF/HTML/DOCX conversions, browser-response headers, temporary-file cleanup, failure responses and fresh report selection.

A separate two-row synthetic dataset was validated and cleaned. The report link opened a new browser tab with the real generated HTML report for saved version 2, showing its one applied correction and no appendices. Original research datasets were not used. The existing user workspace was not modified.
