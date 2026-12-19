# Report card: bookshoot — iPhone Camera photos of a book → ordered pages → PDF → OCR
# Code: bin/bookshoot, bookshoot/bookshoot-core.swift · Lessons: analysis/jvmoloney-book-capture-lessons-2026-12-19.md
Feature: one command turns phone photos of a book into a finished, OCR'd PDF

  @hw-verified
  Scenario: printed page numbers name the pages
    Given photos page029, page033, page040 of Out of the Shadows
    Then bookshoot-core pagenum reads 29, 33, 40
    # front-matter page 13 read "-" → left for Esa to name (correct behaviour)

  @hw-verified
  Scenario: report gaps against PAGES.md blanks and build the PDF
    Given jvmoloney with blanks 2, 8, 10, 12
    Then it reports "Missing: 14–28, 36" and writes jvmoloney.pdf with 20 pages

  @built
  Scenario: pull only new photos over USB, closing GlassMirror so nothing fights for the phone
  @built
  Scenario: non-page photos go to not-pages/, never into the book
  @built
  Scenario: a retake replaces the older photo of the same page (old → replaced/)
  @built
  Scenario: OCR is sent automatically (convey ocr-submit) once no page is missing, once per PDF
