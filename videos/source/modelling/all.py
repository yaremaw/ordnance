from comp import *; from multiprocessing import Pool
L=json.load(open(B+'full/log.json')); C={t:cursors(L,t) for t in 'wt'}
def one(a): i,t=a; get('full',L,C[t],i,t).save(f'{B}fin/{t}_{i+1:04d}.png',compress_level=1)
if __name__=='__main__':
    os.makedirs(B+'fin',exist_ok=True)
    with Pool(3) as p: p.map(one,[(i,t) for i in range(len(L)) for t in 'wt'],chunksize=8)
    print(len(L))
