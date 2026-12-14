from comp import *; from multiprocessing import Pool
def one(a):
    r,t=a; comp('full',r,t).save(f'{B}fin/{t}_{r["f"]:04d}.png',compress_level=1)
if __name__=='__main__':
    os.makedirs(B+'fin',exist_ok=True); L=json.load(open(B+'full/log.json'))
    with Pool(3) as p: p.map(one,[(r,t) for r in L for t in 'wt'],chunksize=8)
    print(len(L))
