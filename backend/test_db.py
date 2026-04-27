import asyncio, asyncpg
async def main():
    pool = await asyncpg.create_pool(host='localhost', port=5432, database='foodloop', user='foodloop_admin', password='hackathon_password_123')
    conn = await pool.acquire()
    rows = await conn.fetch("SELECT id, ngo_id, status FROM food_batches")
    for r in rows:
        print(dict(r))
    await pool.close()
asyncio.run(main())
