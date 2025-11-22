# Use Python for generating vote data and ab for load testing
FROM python:3.12-slim

# Install Apache Benchmark
RUN apt-get update && apt-get install -y apache2-utils && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Copy scripts
COPY make-data.py .
COPY generate-votes.sh .

# Make the shell script executable
RUN chmod +x generate-votes.sh

# Run the shell script by default
CMD ["./generate-votes.sh"]
