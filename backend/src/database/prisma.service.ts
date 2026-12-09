import { Injectable, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { PrismaPg } from '@prisma/adapter-pg';

import { PrismaClient } from '../../generated/prisma/client';

@Injectable()
export class PrismaService
  extends PrismaClient
  implements OnModuleInit, OnModuleDestroy
{
  constructor() {
    const connectionString = process.env.DATABASE_URL;
    if (!connectionString || !/^postgres(?:ql)?:\/\//.test(connectionString))
      throw new Error('DATABASE_URL phải là chuỗi kết nối PostgreSQL hợp lệ.');
    super({
      adapter: new PrismaPg({
        connectionString,
        connectionTimeoutMillis: 10000,
      }),
    });
  }

  async onModuleInit(): Promise<void> {
    await this.$connect();
    // The adapter can create its pool without opening a database connection.
    // Verify a real query before exposing routes or starting background jobs.
    await this.$queryRaw`SELECT 1`;
  }

  async onModuleDestroy(): Promise<void> {
    await this.$disconnect();
  }
}
