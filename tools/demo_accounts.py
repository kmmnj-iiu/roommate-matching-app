"""시연용 학생 계정 60명 만들기 / 시연 기록 초기화

학교 명단으로 계정을 미리 만드는 것처럼, tools/demo_students.json 의 학생들(학번·이름·생년월일·닉네임·동)을
Firebase Auth 이메일/비밀번호 계정(학번@student.roomfit.app, 비밀번호 = 생년월일 6자리 YYMMDD)으로 만들고,
각자 로그인한 상태로 users/{uid} 에 학교 명단 정보와 닉네임, 생활 프로필을 저장한다.
생활 프로필(흡연·취침·기상·요일별 첫 수업·생활습관·중요도 순위)은 create 할 때마다 무작위로 새로 정한다.
EMPTY_PROFILE_IDS 의 학생(2026100001 김민준)은 생활 프로필 없이 명단 정보와 매칭 방식만 저장한다.
같은 프로필을 다시 만들려면 출력된 시드를 --seed 로 넘긴다.
(별도 관리자 키 없이 lib/config/firebase_config.dart 의 웹 API 키만 쓴다. Firestore 보안 규칙도 그대로 지킨다)

사용법 (프로젝트 폴더에서):
  python tools/demo_accounts.py create            # 계정 만들기 (이미 있으면 로그인해서 프로필만 새로 무작위 저장)
  python tools/demo_accounts.py create --seed 7   # 시드 7로 만든 프로필을 그대로 다시 저장
  python tools/demo_accounts.py reset    # 시연 기록 지우기: 시연 학생들의 확정(matches)·신청(likes)·쪽지(chats)
예전 비밀번호로 만든 계정이 있으면 create 가 그 비밀번호를 한 번 물어보고 생년월일로 바꾼다.
"""
import getpass
import json
import os
import random
import re
import sys
import time
import urllib.error
import urllib.request

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
STUDENTS = os.path.join(os.path.dirname(__file__), 'demo_students.json')
EMAIL_DOMAIN = 'student.roomfit.app'
HABIT_ITEMS = ['잠귀 예민도', '코골이 여부', '청소 빈도', '방 안 식사', '방 안 통화', '음주 빈도']
WEEKDAYS = ['월', '화', '수', '목', '금']
CLASSES = ['09:00', '10:00', '11:00', '13:00', '14:00']  # 첫 수업 시각 (12시는 없음)


def firebase_config():
    text = open(os.path.join(ROOT, 'lib', 'config', 'firebase_config.dart'), encoding='utf-8').read()
    api_key = re.search(r"apiKey:\s*'([^']+)'", text).group(1)
    project = re.search(r"projectId:\s*'([^']+)'", text).group(1)
    return api_key, project


API_KEY, PROJECT = firebase_config()
FIRESTORE = f'https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents'


def request(method, url, body=None, token=None):
    data = None if body is None else json.dumps(body).encode('utf-8')
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header('Content-Type', 'application/json')
    if token:
        req.add_header('Authorization', f'Bearer {token}')
    try:
        with urllib.request.urlopen(req, timeout=30) as res:
            raw = res.read().decode('utf-8')
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        detail = e.read().decode('utf-8')
        raise RuntimeError(f'{e.code} {detail[:300]}') from None


# ---------------------------------------------------------------- 로그인
AUTH = 'https://identitytoolkit.googleapis.com/v1/accounts'
_old_password = None  # 예전 비밀번호 (필요할 때 한 번만 묻는다)


def sign_in(student_id, password):
    body = {'email': f'{student_id}@{EMAIL_DOMAIN}', 'password': password, 'returnSecureToken': True}
    res = request('POST', f'{AUTH}:signInWithPassword?key={API_KEY}', body)
    return res['idToken'], res['localId']


def sign_up_or_in(student_id, birth):
    """비밀번호를 생년월일로 해서 가입하거나 로그인한다. (idToken, uid, 새로 만들었는지)
    예전 비밀번호로 만든 계정이면 그 비밀번호로 로그인한 뒤 생년월일로 바꾼다."""
    global _old_password
    body = {'email': f'{student_id}@{EMAIL_DOMAIN}', 'password': birth, 'returnSecureToken': True}
    try:
        res = request('POST', f'{AUTH}:signUp?key={API_KEY}', body)
        return res['idToken'], res['localId'], True
    except RuntimeError as e:
        if 'EMAIL_EXISTS' not in str(e):
            raise
    try:
        return (*sign_in(student_id, birth), False)
    except RuntimeError as e:
        if 'INVALID' not in str(e):
            raise
    if _old_password is None:
        _old_password = (getpass.getpass('예전 시연 비밀번호 (생년월일로 바꾸려면 필요): ')
                         if sys.stdin.isatty() else sys.stdin.readline().strip())
    token, uid = sign_in(student_id, _old_password)
    res = request('POST', f'{AUTH}:update?key={API_KEY}',
                  {'idToken': token, 'password': birth, 'returnSecureToken': True})
    return res['idToken'], uid, False


# ---------------------------------------------------------------- Firestore 값 변환
def to_value(v):
    if isinstance(v, bool):
        return {'booleanValue': v}
    if isinstance(v, int):
        return {'integerValue': str(v)}
    if isinstance(v, str):
        return {'stringValue': v}
    if isinstance(v, list):
        return {'arrayValue': {'values': [to_value(x) for x in v]}}
    raise TypeError(v)


def hhmm(minutes):
    minutes %= 1440
    return f'{minutes // 60:02d}:{minutes % 60:02d}'


def to_minutes(text):
    h, m = map(int, text.split(':'))
    return h * 60 + m


# 시연 데이터가 골고루 섞이도록 항목마다 정한 인원 비율 (60명 기준. 실제 통계가 아니라 시연용으로 정한 값)
# create 할 때마다 누가 어떤 값을 갖는지만 무작위로 바뀌고, 항목별 인원 수는 늘 같다
MIX = {
    'smoking': {'O': 24, 'X': 36},  # 흡연 40%: 흡연·비흡연 그룹이 둘 다 넉넉하게
    'light_sleeper': {'O': 30, 'X': 30},  # 잠귀 예민 50%
    'snoring': {'O': 15, 'X': 45},  # 코골이 25%: 잠귀 예민한 학생과 부딪히는 쌍이 생기도록
    'eat_in_room': {'O': 20, 'X': 20, '상관없음': 20},
    'call_in_room': {'O': 20, 'X': 20, '상관없음': 20},
    'drinking_per_week': {0: 9, 1: 14, 2: 14, 3: 10, 4: 8, 5: 5},
    'cleaning_per_week': {1: 3, 2: 9, 3: 14, 4: 14, 5: 10, 6: 6, 7: 4},
}
# 매칭 방식: 반은 '알아서 매칭', 반은 '추천 보고 직접 고르기' (선생님 자동 배정과 학생 추천을 둘 다 시연)
PREFERENCE_MIX = {'auto': 30, 'choose': 30}
NO_CLASS_RATE = 0.12  # 요일마다 수업이 없을 확률
# 생활 프로필을 비워 두는 학생 (로그인하면 내 정보 등록 화면부터 시작하는 것을 시연).
# 이 학생 몫으로 뽑힌 프로필은 버리고 매칭 방식만 저장하므로, 나머지 59명의 항목별 인원은 MIX와 1명까지 다를 수 있다
EMPTY_PROFILE_IDS = {'2026100001'}


def deck(counts, n, rng):
    """정한 인원 비율대로 n명분 값을 만들어 섞는다 (n이 60이 아니면 비율로 맞춘다)"""
    total = sum(counts.values())
    values = [v for v, c in counts.items() for _ in range(round(c * n / total))]
    values = (values + [rng.choice(list(counts)) for _ in range(n)])[:n]
    rng.shuffle(values)
    return values


def random_schedule(first, rng):
    """취침 23:00~05:00, 기상 07:00~13:00, 요일별 첫 수업 09~14시(12시 없음).
    first: 그 학생의 가장 이른 첫 수업 (아침형~오후형이 고르게 나오도록 바깥에서 나눠 준다)"""
    k = CLASSES.index(first)
    near = CLASSES[k:k + 2]  # 다른 요일은 그 시각이나 바로 다음 시각
    daily = [rng.choice(near) if rng.random() > NO_CLASS_RATE else '수업 없음' for _ in WEEKDAYS]
    if first not in daily:
        daily[rng.randrange(len(daily))] = first
    while True:
        wake = rng.randrange(7 * 60, min(13 * 60, to_minutes(first) - 30) + 1, 10)  # 첫 수업 30분 전까지 기상
        sleep = wake + 1440 - rng.randrange(6 * 60, 9 * 60 + 1, 10)  # 6~9시간 잠
        if 23 * 60 <= sleep <= 29 * 60:  # 23:00 ~ 다음 날 05:00
            break
    return {
        'sleep': hhmm(sleep),
        'wake': hhmm(wake),
        'first_class': ', '.join(f'{d} {v}' for d, v in zip(WEEKDAYS, daily)),
        'daily_first_classes': daily,
    }


def random_profiles(n, rng):
    """n명분 무작위 생활 프로필"""
    decks = {key: deck(counts, n, rng) for key, counts in MIX.items()}
    firsts = deck({c: 1 for c in CLASSES}, n, rng)  # 가장 이른 첫 수업: 다섯 시각에 같은 인원
    profiles = []
    for i in range(n):
        priorities = HABIT_ITEMS[:]
        rng.shuffle(priorities)
        profiles.append({
            **{key: decks[key][i] for key in MIX},
            **random_schedule(firsts[i], rng),
            'rank3_priorities': priorities,
        })
    # 매칭 방식은 맨 마지막에 뽑는다 (예전 시드로 만든 생활 프로필이 그대로 나오도록)
    for profile, preference in zip(profiles, deck(PREFERENCE_MIX, n, rng)):
        profile['matching_preference'] = preference
    return profiles


def profile_fields(student, uid, profile):
    data = {
        'student_id': student['student_id'],
        'name': student['name'],
        'birth_date': student['birth'],
        'nickname': student['nickname'],
        'dorm': student['dorm'],
        **profile,
        'uid': uid,
    }
    fields = {k: to_value(v) for k, v in data.items()}
    fields['updatedAt'] = {'timestampValue': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())}
    return fields


def create(seed=None):
    students = json.load(open(STUDENTS, encoding='utf-8'))
    if seed is None:
        seed = random.randrange(1_000_000)
    print(f'생활 프로필 시드: {seed} (같은 프로필을 다시 만들려면 --seed {seed})')
    profiles = random_profiles(len(students), random.Random(seed))
    made = existed = 0
    for i, (s, profile) in enumerate(zip(students, profiles), 1):
        empty = s['student_id'] in EMPTY_PROFILE_IDS
        if empty:
            profile = {'matching_preference': profile['matching_preference']}
        token, uid, is_new = sign_up_or_in(s['student_id'], s['birth'])
        request('PATCH', f'{FIRESTORE}/users/{uid}', {'fields': profile_fields(s, uid, profile)}, token)
        made += is_new
        existed += not is_new
        note = '가입' if is_new else '이미 있음 → 프로필 갱신'
        print(f"[{i:2d}/{len(students)}] {s['student_id']} {s['name']} {note}{' (생활 프로필 비움)' if empty else ''}")
        time.sleep(0.2)  # 가입 요청이 너무 몰리지 않게
    print(f'완료: 새로 가입 {made}명, 기존 계정 {existed}명')


# ---------------------------------------------------------------- 시연 기록 초기화
def list_docs(collection, token):
    docs, page = [], None
    while True:
        url = f'{FIRESTORE}/{collection}?pageSize=300' + (f'&pageToken={page}' if page else '')
        res = request('GET', url, token=token)
        docs += res.get('documents', [])
        page = res.get('nextPageToken')
        if not page:
            return docs


def field(doc, name):
    v = doc.get('fields', {}).get(name, {})
    return v.get('stringValue')


def reset():
    students = json.load(open(STUDENTS, encoding='utf-8'))
    ids = {s['student_id'] for s in students}
    # 예전 샘플 학번(STU_/seed-)으로 남은 기록도 같이 지운다
    def is_demo(sid):
        return sid in ids or (sid or '').startswith(('STU_', 'seed-'))

    token, _ = sign_in(students[0]['student_id'], students[0]['birth'])
    deleted = {'matches': 0, 'likes': 0, 'chats': 0}

    for doc in list_docs('matches', token):
        if is_demo(doc['name'].rsplit('/', 1)[-1]):
            request('DELETE', f"https://firestore.googleapis.com/v1/{doc['name']}", token=token)
            deleted['matches'] += 1
    for doc in list_docs('likes', token):
        if is_demo(field(doc, 'fromId')) or is_demo(field(doc, 'toId')):
            request('DELETE', f"https://firestore.googleapis.com/v1/{doc['name']}", token=token)
            deleted['likes'] += 1
    for doc in list_docs('chats', token):
        chat_id = doc['name'].rsplit('/', 1)[-1]
        if any(is_demo(part) for part in chat_id.split('__')):
            for msg in list_docs(f'chats/{chat_id}/messages', token):
                request('DELETE', f"https://firestore.googleapis.com/v1/{msg['name']}", token=token)
            request('DELETE', f"https://firestore.googleapis.com/v1/{doc['name']}", token=token)
            deleted['chats'] += 1
    print(f"지운 기록: 확정 {deleted['matches']}건, 신청 {deleted['likes']}건, 쪽지방 {deleted['chats']}개")


def main():
    args = sys.argv[1:]
    if args[:1] == ['reset'] and len(args) == 1:
        reset()
    elif args[:1] == ['create'] and len(args) == 1:
        create()
    elif args[:1] == ['create'] and len(args) == 3 and args[1] == '--seed' and args[2].isdigit():
        create(int(args[2]))
    else:
        print(__doc__)
        sys.exit(1)


if __name__ == '__main__':
    main()
