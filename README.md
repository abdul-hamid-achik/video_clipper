# Video Clipper

A Phoenix LiveView application that uses OpenAI's GPT-4 Vision API to extract video clips based on text descriptions.

## Features

- 📹 Upload videos up to 500MB
- 🤖 AI-powered scene analysis using OpenAI GPT-4 Vision
- ✂️ Automatic clip extraction based on text descriptions
- 📊 Real-time processing progress updates
- ☁️ S3 storage support with local fallback
- 🎨 Modern, responsive UI built with Tailwind CSS

## Prerequisites

- Elixir 1.15+ and Erlang/OTP 27+
- PostgreSQL 16+ (or use Docker)
- FFmpeg installed and available in PATH
- OpenAI API key (for GPT-4 Vision)
- AWS S3 bucket (optional, falls back to local storage)
- Docker and Docker Compose (optional, for easy setup)

## Setup

### Using Docker (Recommended for Development)

1. Clone the repository and navigate to the project directory:

```bash
cd video_clipper
```

2. Copy the example environment file and configure your settings:

```bash
cp .env.example .env
# Edit .env and add your OpenAI API key and AWS credentials
```

3. Start PostgreSQL with Docker Compose:

```bash
docker-compose up -d postgres
```

4. Install dependencies:

```bash
mix deps.get
```

5. Create and migrate the database:

```bash
mix ecto.create
mix ecto.migrate
```

6. Install Node.js dependencies:

```bash
cd assets && npm install && cd ..
```

7. Start the Phoenix server:

```bash
mix phx.server
```

8. Visit [`localhost:4000`](http://localhost:4000) in your browser

### Using Docker for Full Application

```bash
docker-compose up
```

The application will be available at `http://localhost:4000`

### Manual Setup (Without Docker)

1. Install PostgreSQL and start the service
2. Follow steps 2, 4-7 from the Docker setup above

## Configuration

### Environment Variables

Copy `.env.example` to `.env` and configure:

```bash
# Required
OPENAI_API_KEY=your_openai_api_key_here

# Optional (for S3 storage)
AWS_ACCESS_KEY_ID=your_aws_access_key_id
AWS_SECRET_ACCESS_KEY=your_aws_secret_access_key
AWS_S3_BUCKET=your_s3_bucket_name
AWS_REGION=us-east-1
```

### Database Configuration

Edit `config/dev.exs` or use the `DATABASE_URL` environment variable:

```elixir
config :video_clipper, VideoClipper.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "video_clipper_dev"
```

## Usage

1. **Upload a Video**: Navigate to the home page and upload a video file (up to 500MB)
2. **Describe Your Clips**: Enter a text description of the clips you want to extract
   - Example: "person speaking at podium"
   - Example: "outdoor scenes with mountains"
3. **Process**: Click "Upload and Process" to start the analysis
4. **View Results**: Monitor real-time progress and view extracted clips when complete
5. **Download**: Download individual clips or view them in the browser

## Architecture

### Core Modules

- **VideoLive**: LiveView for video upload and real-time updates
- **VideoController**: Handles video and clip retrieval
- **VideoProcessor**: FFmpeg integration for video processing
- **OpenAIAnalyzer**: GPT-4 Vision API integration for scene analysis
- **VideoProcessingJob**: Oban worker for background processing
- **StorageService**: S3 upload management with local fallback

### Database Schema

- **videos**: Stores video metadata and processing status
- **clips**: Stores extracted clip information
- **processing_jobs**: Tracks background job progress
- **oban_jobs**: Oban's job queue (managed automatically)

### Processing Workflow

1. User uploads video and provides description
2. Video metadata is extracted using FFmpeg
3. Original video is uploaded to S3 (or stored locally)
4. Frames are extracted at 3-second intervals
5. Frames are analyzed using OpenAI GPT-4 Vision API
6. Matching segments are identified based on confidence scores (>0.7)
7. Video segments are extracted and uploaded
8. Thumbnails are generated for each clip
9. User is notified when processing completes

## API Endpoints

- `GET /` - Home page with upload form
- `GET /videos` - List all videos
- `GET /videos/:id` - View video details and clips
- `DELETE /videos/:id` - Delete a video
- `GET /api/videos/:id/clips` - Get clips as JSON
- `GET /clips/:id/download` - Download a clip

## Testing

```bash
mix test
```

## Production Deployment

1. Set production environment variables
2. Generate a secret key base: `mix phx.gen.secret`
3. Build the production release:

```bash
MIX_ENV=prod mix release
```

4. Run migrations:

```bash
_build/prod/rel/video_clipper/bin/video_clipper eval "VideoClipper.Release.migrate"
```

5. Start the server:

```bash
PHX_SERVER=true _build/prod/rel/video_clipper/bin/video_clipper start
```

### Using Docker for Production

```bash
docker build --target production -t video_clipper:latest .
docker run -p 4000:4000 --env-file .env video_clipper:latest
```

## Troubleshooting

### FFmpeg Not Found

Ensure FFmpeg is installed and available in your PATH:

```bash
ffmpeg -version
```

### OpenAI API Errors

- Check that your API key is correct
- Ensure you have GPT-4 Vision API access
- Monitor rate limits and quotas

### S3 Upload Failures

- Verify AWS credentials are correct
- Check bucket permissions and CORS settings
- Application will fall back to local storage if S3 fails

## License

This project is licensed under the MIT License.

## Contributing

Contributions are welcome! Please open an issue or submit a pull request.