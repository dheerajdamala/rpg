const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const { logger } = require('./config/logger');

// Routes
const authRoutes = require('./routes/auth.routes');
const userRoutes = require('./routes/user.routes');
const taskRoutes = require('./routes/task.routes');
const characterRoutes = require('./routes/character.routes');
const inventoryRoutes = require('./routes/inventory.routes');
const leaderboardRoutes = require('./routes/leaderboard.routes');
const aiRoutes = require('./routes/ai.routes');

// Middleware
const { verifyToken } = require('./middleware/auth');
const errorHandler = require('./middleware/errorHandler');

const app = express();

// Security & parsing
app.use(helmet());
app.use(cors({ origin: '*' }));
app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true }));

// Rate limiting
const limiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 minutes
  max: 100,
  message: { error: 'Too many requests, please try again later.' }
});
app.use(limiter);

// Request logging
app.use((req, res, next) => {
  logger.info(`${req.method} ${req.path}`);
  next();
});

// Health check (public)
app.get('/health', (req, res) => {
  res.json({ status: 'ok', game: 'Real Life RPG', version: '1.0.0' });
});

// App update metadata (public) — checks env vars, GitHub API, or redirect fallback
let _versionCache = { data: null, expiresAt: 0 };

const fetchLatestReleaseMeta = async (repo) => {
  const axios = require('axios');
  const headers = {
    Accept: 'application/vnd.github+json',
    'User-Agent': 'RealLifeRPG-Backend/1.0',
    ...(process.env.GITHUB_TOKEN && {
      Authorization: `Bearer ${process.env.GITHUB_TOKEN}`,
    }),
  };

  try {
    const { data } = await axios.get(
      `https://api.github.com/repos/${repo}/releases/latest`,
      { timeout: 8000, headers }
    );
    const rawTag = String(data.tag_name || '').trim();
    const cleaned = rawTag.replace(/^v/i, '');
    const [verPart, buildPart] = cleaned.split('+');
    const apkAsset = (data.assets || []).find(a =>
      String(a.name || '').toLowerCase().endsWith('.apk')
    );
    if (verPart && apkAsset?.browser_download_url) {
      return {
        version: verPart,
        buildNumber: Number(buildPart || 1),
        apkUrl: apkAsset.browser_download_url,
        notes: data.body || 'Bug fixes and improvements.',
      };
    }
  } catch (apiErr) {
    logger.warn(`GitHub API version check failed (${apiErr.response?.status || apiErr.message}); trying redirect fallback`);
  }

  // Fallback: GitHub web redirect (no API rate limit, never needs auth)
  const redirRes = await axios.get(
    `https://github.com/${repo}/releases/latest`,
    {
      timeout: 8000,
      maxRedirects: 0,
      validateStatus: s => s >= 200 && s < 400,
      headers: { 'User-Agent': 'RealLifeRPG-Backend/1.0' },
    }
  );
  const location = String(redirRes.headers?.location || '');
  const match = location.match(/\/releases\/tag\/([^/?#]+)/);
  if (!match) return null;
  const encodedTag = match[1];
  const decodedTag = decodeURIComponent(encodedTag);
  const cleaned = decodedTag.replace(/^v/i, '');
  const [verPart, buildPart] = cleaned.split('+');
  return {
    version: verPart || '1.0.0',
    buildNumber: Number(buildPart || 1),
    apkUrl: `https://github.com/${repo}/releases/download/${encodedTag}/app-release.apk`,
    notes: 'New update available! Tap Update Now to install.',
  };
};

app.get('/api/app/version', async (req, res) => {
  try {
    const envVersion = process.env.APP_LATEST_VERSION;
    const envUrl = process.env.APP_APK_URL;
    if (envVersion && envUrl) {
      return res.json({
        version: envVersion,
        buildNumber: Number(process.env.APP_LATEST_BUILD || 1),
        apkUrl: envUrl,
        notes: process.env.APP_RELEASE_NOTES || 'Bug fixes and improvements.',
      });
    }

    if (_versionCache.data && Date.now() < _versionCache.expiresAt) {
      return res.json(_versionCache.data);
    }

    const repo = process.env.GITHUB_REPO || 'dheerajdamala/rpg';
    const meta = await fetchLatestReleaseMeta(repo);
    if (meta) {
      _versionCache = { data: meta, expiresAt: Date.now() + 2 * 60 * 1000 };
      return res.json(meta);
    }

    return res.json({
      version: '1.0.0',
      buildNumber: 1,
      apkUrl: '',
      notes: 'You are on the latest available version.',
    });
  } catch (err) {
    logger.error(`Version check failed: ${err.message}`);
    return res.json({
      version: '1.0.0',
      buildNumber: 1,
      apkUrl: '',
      notes: 'You are on the latest available version.',
    });
  }
});

// Public routes
app.use('/api/auth', authRoutes);

// Protected routes (require Firebase token)
app.use('/api/users', verifyToken, userRoutes);
app.use('/api/tasks', verifyToken, taskRoutes);
app.use('/api/character', verifyToken, characterRoutes);
app.use('/api/inventory', verifyToken, inventoryRoutes);
app.use('/api/leaderboard', verifyToken, leaderboardRoutes);
app.use('/api/ai', verifyToken, aiRoutes);

// Error handler
app.use(errorHandler);

module.exports = app;
