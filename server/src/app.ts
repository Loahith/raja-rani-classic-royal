import cors from 'cors';
import express, { Express } from 'express';
import { ServerConfig } from './config/env.js';

export function createApp(config: ServerConfig): Express {
  const app = express();

  app.use(
    cors({
      origin: config.clientOrigins,
      credentials: true,
    }),
  );
  app.use(express.json());

  app.get('/', (_req, res) => {
    res.status(200).json({
      service: 'raja-rani-classic-royal-server',
      status: 'ok',
      environment: config.nodeEnv,
      health: '/health',
    });
  });

  app.get('/health', (_req, res) => {
    res.json({
      status: 'ok',
      service: 'raja-rani-classic-royal-server',
      environment: config.nodeEnv,
      timestamp: new Date().toISOString(),
    });
  });

  return app;
}
