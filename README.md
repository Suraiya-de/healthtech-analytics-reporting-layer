# HealthTech Analytics Reporting Layer

A PostgreSQL-based healthcare analytics project focused on building a separate reporting layer for clinical data.

## Project Overview

This project explores how to transform an existing clinical database into a reporting system that supports faster and more reliable healthcare analytics.

The work involves investigating the source database, identifying data-quality and performance challenges, designing a dimensional reporting model, implementing data-loading processes, and evaluating query performance.

The reporting layer will support four key analytical requirements:

1. Monthly encounter volumes and distinct patient counts by specialty and visit type.
2. Diagnosis and procedure combinations.
3. Thirty-day readmission rates by specialty.
4. Monthly revenue by specialty.

## Objectives

- Analyse the structure and quality of the source clinical database.
- Design a reporting data model using dimensional modelling principles.
- Implement a PostgreSQL reporting layer.
- Develop reliable and repeatable data-loading processes.
- Track historical provider department changes using Slowly Changing Dimensions.
- Evaluate query performance and indexing strategies.
- Compare relational and NoSQL storage approaches.
- Document technical decisions and communicate findings clearly.

## Technologies

- PostgreSQL 16
- Docker and Docker Compose
- SQL
- Python 3.9+
- pandas
- Git and GitHub

## Repository Structure

```text
docs/        Project documentation and findings
diagrams/    Source and reporting database diagrams
sql/         SQL scripts and queries
src/         ETL and supporting Python code
tests/       Validation and testing
reports/     Performance and data-quality reports
scripts/     Helper scripts
data/        Local data storage (excluded from Git)
```

## Project Status

**Status:** Preparation

The development environment and repository structure are being prepared. The supplied lab resources and clinical dataset will be added locally when received from the instructor.

## Data Protection

Clinical source data, processed datasets, passwords, environment files and other sensitive information must not be committed to this repository.

The original clinical database will be treated as a read-only source. Reporting structures and transformations will be developed separately.

## Getting Started

The project uses Docker Compose to run PostgreSQL locally.

Setup instructions will be added after the official lab bundle is received and its configuration has been reviewed.

## Learning and Documentation

Project findings, architecture decisions, database diagrams, implementation notes and performance measurements will be documented throughout development.
