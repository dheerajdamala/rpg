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

// App update metadata (public) — checks env vars or latest GitHub Release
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

    const axios = require('axios');
    const repo = process.env.GITHUB_REPO || 'dheerajdamala/rpg';
    const { data } = await axios.get(`https://api.github.com/repos/${repo}/releases/latest`, {
      timeout: 8000,
      headers: { Accept: 'application/vnd.github+json' },
    });
    const tag = String(data.tag_name || '1.0.0').replace(/^v/i, '');
    const [verPart, buildPart] = tag.split('+');
    const apkAsset = (data.assets || []).find(a =>
      String(a.name || '').toLowerCase().endsWith('.apk')
    );
    return res.json({
      version: verPart || '1.0.0',
      buildNumber: Number(buildPart || 1),
      apkUrl: apkAsset ? apkAsset.browser_download_url : '',
      notes: data.body || 'Bug fixes and improvements.',
    });
  } catch (_) {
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
