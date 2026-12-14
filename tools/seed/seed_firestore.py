#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Nạp dữ liệu ban đầu của VocaBoost lên Cloud Firestore.

Nạp: topics, vocabularies, badges_master (đúng tên collection/field trong master_plan_v33.json).
An toàn khi chạy lại: ID tài liệu cố định => chạy lại chỉ GHI ĐÈ, không tạo bản sao.

Cách dùng (chạy trong thư mục tools/seed):
  1) Chạy thử, chỉ kiểm tra dữ liệu, KHÔNG cần khóa, KHÔNG ghi gì:
       python seed_firestore.py --dry-run
  2) Nạp thật (cần khóa service account, TUYỆT ĐỐI không commit khóa này lên git):
       python seed_firestore.py --key ../secrets/serviceAccountKey.json
  3) Chỉ THÊM từ vựng mới, không ghi đè, không đụng badges_master (cập nhật totalWords):
       python seed_firestore.py --key ../secrets/serviceAccountKey.json --only-new
     - ID chưa tồn tại VÀ word (lower) chưa có trên Firestore -> tạo mới bằng batch.create.
     - Lưu ý: từ cũ đã bị xóa trong app (admin xóa) mà còn trong CSV sẽ được TẠO LẠI.
     - Chạy thật KHÔNG có --only-new: in cảnh báo về việc GHI ĐÈ rồi yêu cầu
       gõ 'yes' để tiếp tục (hoặc truyền --yes để bỏ qua).
"""
import argparse, csv, json, re, sys, unicodedata
from pathlib import Path

HERE = Path(__file__).resolve().parent
CEFR = {"A1", "A2", "B1"}
POS = {"n", "v", "adj", "adv"}                      # theo plan: partOfSpeech n/v/adj/adv
REQUIRED_COLS = ["topicId", "word", "partOfSpeech", "cefr_level", "ipa", "meaning", "exampleEn", "exampleVi"]

# ── Giới hạn độ dài (khớp AdminConstants trong app — xem lib/core/constants/admin_constants.dart) ──
MAX_WORD_LEN = 50          # AdminConstants.vocabWordMaxLength
MAX_MEANING_LEN = 100      # AdminConstants.vocabMeaningMaxLength
MAX_IPA_LEN = 50           # AdminConstants.vocabIpaMaxLength
MAX_EXAMPLE_LEN = 200      # AdminConstants.vocabExampleMaxLength (áp dụng cho cả exampleEn và exampleVi)

BATCH_SIZE = 400           # giới hạn batch của Firestore là 500 (dùng 400 để dư an toàn)


def slug(text: str) -> str:
    t = unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode("ascii")
    return re.sub(r"[^a-z0-9]+", "_", t.lower()).strip("_")


def load_topics(base_dir=None):
    base = Path(base_dir) if base_dir else HERE
    topics = json.loads((base / "topics.json").read_text(encoding="utf-8"))
    ids = [t["id"] for t in topics]
    if len(ids) != len(set(ids)):
        sys.exit("LỖI: topics.json có id trùng nhau")
    return topics


def load_badges(base_dir=None):
    base = Path(base_dir) if base_dir else HERE
    return json.loads((base / "badges.json").read_text(encoding="utf-8"))


def load_vocab(topic_ids, base_dir=None):
    """Đọc vocab_seed.csv; trả (rows, raw_rows).

    rows: [(doc_id, dict)] với giá trị đã strip (dùng để build docs).
    raw_rows: [dict] giá trị GỐC chưa strip (phục vụ cảnh báo khoảng trắng).
    """
    base = Path(base_dir) if base_dir else HERE
    errors, rows, seen = [], [], set()
    raw_rows = []
    with open(base / "vocab_seed.csv", newline="", encoding="utf-8-sig") as f:
        reader = csv.DictReader(f)
        missing = [c for c in REQUIRED_COLS if c not in (reader.fieldnames or [])]
        if missing:
            sys.exit(f"LỖI: vocab_seed.csv thiếu cột: {missing}")
        for n, r in enumerate(reader, start=2):          # dòng 1 là tiêu đề
            raw_rows.append(dict(r))
            r = {k: (v or "").strip() for k, v in r.items()}
            where = f"dòng {n} ({r.get('word','?')})"
            for c in REQUIRED_COLS:
                if not r[c]:
                    errors.append(f"{where}: cột '{c}' đang trống")
            if r["topicId"] not in topic_ids:
                errors.append(f"{where}: topicId '{r['topicId']}' không có trong topics.json")
            if r["cefr_level"] not in CEFR:
                errors.append(f"{where}: cefr_level '{r['cefr_level']}' không thuộc {sorted(CEFR)}")
            if r["partOfSpeech"] not in POS:
                errors.append(f"{where}: partOfSpeech '{r['partOfSpeech']}' không thuộc {sorted(POS)}")
            if not (r["ipa"].startswith("/") and r["ipa"].endswith("/") and len(r["ipa"]) >= 3):
                errors.append(f"{where}: ipa phải có dạng /.../ (đang là '{r['ipa']}')")
            doc_id = f"{r['topicId']}_{slug(r['word'])}"
            if doc_id in seen:
                errors.append(f"{where}: trùng từ trong cùng chủ đề (id {doc_id})")
            seen.add(doc_id)
            rows.append((doc_id, r))
    if errors:
        print("PHÁT HIỆN LỖI DỮ LIỆU:")
        for e in errors:
            print("  -", e)
        sys.exit(1)
    return rows, raw_rows


def contains_word_whole(example_en, word):
    """Khớp NGUYÊN TỪ 'word' trong example_en, không phân biệt hoa/thường.

    Dùng đúng luật Dart buildSentenceWithBlank (fill_blank_helpers.dart):
    regex ranh giới từ \\b + escape + \\b, caseSensitive=false.
    re.ASCII để \\w/\\b giống Dart (chỉ khớp chữ cái ASCII).
    """
    if not example_en or not word:
        return False
    return re.search(rf"\b{re.escape(word)}\b", example_en,
                     re.IGNORECASE | re.ASCII) is not None


def validate_lengths(row):
    """(b) Kiểm tra độ dài — giới hạn khớp AdminConstants."""
    msgs = []
    if len(row["word"]) > MAX_WORD_LEN:
        msgs.append(f"word '{row['word']}' dài {len(row['word'])} ký tự (> {MAX_WORD_LEN})")
    if len(row["meaning"]) > MAX_MEANING_LEN:
        msgs.append(f"meaning của '{row['word']}' dài {len(row['meaning'])} ký tự (> {MAX_MEANING_LEN})")
    if len(row["ipa"]) > MAX_IPA_LEN:
        msgs.append(f"ipa của '{row['word']}' dài {len(row['ipa'])} ký tự (> {MAX_IPA_LEN})")
    if len(row["exampleEn"]) > MAX_EXAMPLE_LEN:
        msgs.append(f"exampleEn của '{row['word']}' dài {len(row['exampleEn'])} ký tự (> {MAX_EXAMPLE_LEN})")
    if len(row["exampleVi"]) > MAX_EXAMPLE_LEN:
        msgs.append(f"exampleVi của '{row['word']}' dài {len(row['exampleVi'])} ký tự (> {MAX_EXAMPLE_LEN})")
    return msgs


def validate_cross_topic_duplicates(rows):
    """(a) Trùng 'word' (lower, trim) giữa CÁC chủ đề khác nhau."""
    by_word = {}
    for doc_id, r in rows:
        key = r["word"].lower().strip()
        by_word.setdefault(key, []).append((r["topicId"], doc_id))
    msgs = []
    for key, entries in sorted(by_word.items()):
        topics = {t for t, _ in entries}
        if len(topics) > 1:
            first = entries[0][0]
            for tid, doc_id in entries[1:]:
                msgs.append(
                    f"trùng word '{key}' giữa chủ đề '{first}' và '{tid}' (id {doc_id})")
    return msgs


def validate_word_chars(word):
    """(d) word có ký tự ngoài a–z/A–Z."""
    if re.search(r"[^A-Za-z]", word):
        return [f"word '{word}' chứa ký tự ngoài a–z/A–Z"]
    return []


def validate_example_contains_word(example_en, word):
    """(c) exampleEn không chứa nguyên 'word' (khớp nguyên từ, không phân biệt hoa/thường)."""
    if not contains_word_whole(example_en, word):
        return [f"exampleEn của '{word}' không chứa nguyên từ (khớp nguyên từ, không phân biệt hoa/thường)"]
    return []


def validate_ipa_chars(word, ipa):
    """(e) ipa chứa ký tự ASCII đáng nghi: dấu nháy ' , dấu hai chấm : , chữ 'g'."""
    msgs = []
    if "'" in ipa:
        msgs.append(f"ipa của '{word}' chứa dấu nháy ASCII ' (nên dùng ˈ)")
    if ":" in ipa:
        msgs.append(f"ipa của '{word}' chứa dấu hai chấm ASCII : (nên dùng ː)")
    if "g" in ipa:
        msgs.append(f"ipa của '{word}' chứa 'g' ASCII (nên dùng ɡ)")
    return msgs


def validate_whitespace_control(word, raw_row):
    """(f) meaning/exampleEn/exampleVi có khoảng trắng đầu/cuối hoặc ký tự điều khiển.

    Kiểm tra trên giá trị GỐC (raw, chưa strip) vì load_vocab đã strip sẵn.
    """
    msgs = []
    for col in ("meaning", "exampleEn", "exampleVi"):
        v = raw_row.get(col) or ""
        if v != v.strip():
            msgs.append(f"{col} của '{word}' có khoảng trắng đầu/cuối")
        if any(ord(c) < 32 or ord(c) == 127 for c in v):
            msgs.append(f"{col} của '{word}' chứa ký tự điều khiển")
    return msgs


def validate_row_warnings(row, raw_row):
    """Gom các cảnh báo (c)(d)(e)(f) cho một hàng."""
    warns = []
    warns += validate_example_contains_word(row["exampleEn"], row["word"])
    warns += validate_word_chars(row["word"])
    warns += validate_ipa_chars(row["word"], row["ipa"])
    warns += validate_whitespace_control(row["word"], raw_row)
    return warns


def summarize_by_topic(rows):
    """Tóm tắt theo chủ đề: số từ, phân bố CEFR (A1/A2/B1), loại từ (n/v/adj/adv)."""
    summary = {}
    for _, r in rows:
        s = summary.setdefault(r["topicId"], {"total": 0, "cefr": {}, "pos": {}})
        s["total"] += 1
        s["cefr"][r["cefr_level"]] = s["cefr"].get(r["cefr_level"], 0) + 1
        s["pos"][r["partOfSpeech"]] = s["pos"].get(r["partOfSpeech"], 0) + 1
    return summary


def print_summary_table(summary, topics):
    print("\nTóm tắt theo chủ đề:")
    hdr = (f"{'topicId':<11} {'số từ':>6} {'A1':>4} {'A2':>4} {'B1':>4} "
           f"{'n':>4} {'v':>4} {'adj':>4} {'adv':>4}")
    print(hdr)
    for t in topics:
        s = summary.get(t["id"], {"total": 0, "cefr": {}, "pos": {}})
        print(f"{t['id']:<11} {s['total']:>6} "
              f"{s['cefr'].get('A1', 0):>4} {s['cefr'].get('A2', 0):>4} "
              f"{s['cefr'].get('B1', 0):>4} "
              f"{s['pos'].get('n', 0):>4} {s['pos'].get('v', 0):>4} "
              f"{s['pos'].get('adj', 0):>4} {s['pos'].get('adv', 0):>4}")


def plan_only_new(existing, rows):
    """Phân loại hàng cho --only-new (thuần, không cần Firestore).

    existing: iterable các (doc_id, word) đang tồn tại trong Firestore.
    Trả về:
      to_create                  = [(doc_id, data)] id chưa tồn tại VÀ word (lower)
                                   chưa có ở bất kỳ tài liệu nào (kể cả đã chọn tạo
                                   trong cùng payload).
      skipped_same_id            = [(doc_id, word)] đã có id.
      skipped_same_word_other_id = [(doc_id, word, existing_doc_id)] trùng word (lower)
                                   với một tài liệu khác.
    """
    existing_ids = set()
    existing_words = {}
    for doc_id, word in existing:
        existing_ids.add(doc_id)
        existing_words.setdefault(str(word).lower().strip(), doc_id)

    to_create, skipped_same_id, skipped_same_word_other_id = [], [], []
    planned_words = {}

    for doc_id, r in rows:
        word_key = r["word"].lower().strip()
        if doc_id in existing_ids:
            skipped_same_id.append((doc_id, r["word"]))
        elif word_key in existing_words:
            skipped_same_word_other_id.append((doc_id, r["word"], existing_words[word_key]))
        elif word_key in planned_words:
            skipped_same_word_other_id.append((doc_id, r["word"], planned_words[word_key]))
        else:
            planned_words[word_key] = doc_id
            to_create.append((doc_id, r))
    return to_create, skipped_same_id, skipped_same_word_other_id


def missing_topic_ids(csv_topic_ids, firestore_topic_ids):
    """Trả danh sách (đã sort) topicId có trong CSV nhưng KHÔNG tồn tại trên Firestore."""
    return sorted(set(csv_topic_ids) - set(firestore_topic_ids))


OVERWRITE_WARNING = (
    "CẢNH BÁO: chế độ này GHI ĐÈ chủ đề/từ vựng (mất chỉnh sửa của admin); "
    "dùng --only-new để chỉ thêm từ mới."
)


def confirm_overwrite(input_fn=input):
    """Hỏi xác nhận ghi đè; trả True khi người dùng gõ đúng 'yes'.

    input_fn inject được trong test (thay thế input()).
    """
    answer = input_fn("Gõ 'yes' để tiếp tục, hoặc bất kỳ phím khác để hủy: ")
    return answer.strip().lower() == "yes"


def should_proceed(yes_flag, input_fn=input):
    """Quyết định có tiếp tục ghi đè hay không.

    - yes_flag=True (--yes): bỏ qua hỏi, luôn tiếp tục.
    - Ngược lại: in cảnh báo rồi hỏi qua confirm_overwrite(input_fn).
    """
    if yes_flag:
        return True
    print(OVERWRITE_WARNING)
    return confirm_overwrite(input_fn)


def run_only_new(db, topics, rows):
    """Chế độ --only-new: chỉ thêm từ vựng mới, không ghi đè.

    Luồng:
      1) Đọc id các chủ đề trong Firestore; CSV có topicId không tồn tại
         -> in danh sách và DỪNG (exit 1), không ghi gì.
      2) Đọc các doc vocabularies hiện có (id + word) qua Admin SDK (select(['word'])).
      3) plan_only_new -> (to_create, skipped_same_id, skipped_same_word_other_id).
      4) Ghi bằng batch.create (không ghi đè), chia lô ≤ 400.
      5) Không ghi/ghi đè topics (trừ totalWords), không đụng badges_master.
      6) Sau khi ghi: với mỗi chủ đề trong topics.json, totalWords = số doc
         vocabularies có topicId đó VÀ isActive==true TRONG FIRESTORE (đếm bằng
         stream — tương thích firebase-admin 7.7.0) rồi update ĐÚNG trường totalWords
         của topics/{id}; chủ đề chưa tồn tại -> bỏ qua + cảnh báo.
      7) In tóm tắt kèm totalWords trước -> sau.
    """
    csv_topic_ids = {r["topicId"] for _, r in rows}

    # 1) Chặn topicId không tồn tại TRƯợC khi ghi bất kỳ gì
    topic_snaps = list(db.collection("topics").stream())
    fs_topic_ids = {s.id for s in topic_snaps}
    missing = missing_topic_ids(csv_topic_ids, fs_topic_ids)
    if missing:
        print("LỖI: --only-new dừng vì các chủ đề dưới đây KHÔNG tồn tại trên Firestore "
              "(chưa ghi gì):")
        for tid in missing:
            print(f"  - {tid}")
        sys.exit(1)

    before_total = {s.id: (s.to_dict() or {}).get("totalWords") for s in topic_snaps}

    # 2) Đọc vocabularies hiện có (id + word)
    existing = []
    for s in db.collection("vocabularies").select(["word"]).stream():
        existing.append((s.id, (s.to_dict() or {}).get("word") or ""))

    # 3) Phân loại
    to_create, skipped_same_id, skipped_same_word_other_id = plan_only_new(existing, rows)

    # 4) Ghi bằng batch.create (không ghi đè), lô ≤ 400
    for i in range(0, len(to_create), BATCH_SIZE):
        batch = db.batch()
        for doc_id, data in to_create[i:i + BATCH_SIZE]:
            batch.create(db.collection("vocabularies").document(doc_id), data)
        batch.commit()
    print(f"  ✔ vocabularies: đã TẠO MỚI {len(to_create)} tài liệu (batch.create, không ghi đè)")

    # 5) Tính lại totalWords theo FIRESTORE (isActive == true)
    active_counts = {}
    for s in db.collection("vocabularies").where("isActive", "==", True).select(["topicId"]).stream():
        tid = (s.to_dict() or {}).get("topicId")
        if tid is not None:
            active_counts[tid] = active_counts.get(tid, 0) + 1

    updates, missing_topic_warns = [], []
    for t in topics:
        tid = t["id"]
        if tid not in fs_topic_ids:
            missing_topic_warns.append(tid)
            continue
        updates.append((tid, {"totalWords": active_counts.get(tid, 0)}))
    for i in range(0, len(updates), BATCH_SIZE):
        batch = db.batch()
        for tid, patch in updates[i:i + BATCH_SIZE]:
            batch.update(db.collection("topics").document(tid), patch)
        batch.commit()
    if updates:
        print(f"  ✔ topics: đã cập nhật totalWords của {len(updates)} chủ đề")
    if missing_topic_warns:
        print("CẢNH BÁO: chủ đề trong topics.json không tồn tại trên Firestore -> bỏ qua "
              "(không tạo mới):")
        for tid in missing_topic_warns:
            print(f"  - {tid}")

    # 6) Tóm tắt
    print("\n--- Tóm tắt --only-new ---")
    print(f"Đã có sẵn trên Firestore: {len(existing)} từ")
    print(f"Thêm mới: {len(to_create)} từ")
    print(f"Bỏ qua (cùng id): {len(skipped_same_id)} từ")
    print(f"Bỏ qua (trùng từ khác id): {len(skipped_same_word_other_id)} từ")
    if to_create:
        print("  Thêm mới:")
        for doc_id, r in to_create:
            print(f"    + {doc_id}")
    if skipped_same_id:
        print("  Bỏ qua (cùng id):")
        for doc_id, w in skipped_same_id:
            print(f"    = {doc_id} ({w})")
    if skipped_same_word_other_id:
        print("  Bỏ qua (trùng từ khác id):")
        for doc_id, w, other in skipped_same_word_other_id:
            print(f"    ~ {doc_id} ({w}) đã tồn tại ở {other}")
    print("\nLưu ý: từ cũ đã bị xóa trong app (admin xóa) mà còn trong CSV sẽ được "
          "TẠO LẠI bằng batch.create (vì id chưa tồn tại).")
    print("\ntotalWords (trước -> sau):")
    for t in topics:
        tid = t["id"]
        if tid not in fs_topic_ids:
            print(f"  - {tid}: (chủ đề không tồn tại, bỏ qua)")
        else:
            print(f"  - {tid}: {before_total.get(tid)} -> {active_counts.get(tid, 0)}")


def build_docs(topics, vocab_rows, badges):
    counts = {}
    for _, r in vocab_rows:
        counts[r["topicId"]] = counts.get(r["topicId"], 0) + 1
    topic_docs = [(t["id"], {
        "id": t["id"], "nameVi": t["nameVi"], "nameEn": t["nameEn"], "icon": t["icon"],
        "totalWords": counts.get(t["id"], 0), "order": t["order"], "isActive": True,
    }) for t in topics]
    vocab_docs = [(doc_id, {
        "id": doc_id, "word": r["word"], "meaning": r["meaning"], "ipa": r["ipa"],
        "exampleEn": r["exampleEn"], "exampleVi": r["exampleVi"], "topicId": r["topicId"],
        "partOfSpeech": r["partOfSpeech"], "cefr_level": r["cefr_level"], "isActive": True,
    }) for doc_id, r in vocab_rows]
    badge_docs = [(b["id"], dict(b)) for b in badges]
    return topic_docs, vocab_docs, badge_docs, counts


def commit(db, collection, docs):
    batch, n = db.batch(), 0
    for doc_id, data in docs:
        batch.set(db.collection(collection).document(doc_id), data)
        n += 1
        if n % 400 == 0:                                 # giới hạn batch của Firestore là 500
            batch.commit()
            batch = db.batch()
    batch.commit()
    print(f"  ✔ {collection}: đã ghi {len(docs)} tài liệu")


def main():
    ap = argparse.ArgumentParser(description="Seed dữ liệu VocaBoost lên Firestore")
    ap.add_argument("--key", help="đường dẫn file serviceAccountKey.json (KHÔNG commit file này)")
    ap.add_argument("--dry-run", action="store_true", help="chỉ kiểm tra dữ liệu, không ghi gì")
    ap.add_argument("--only-new", action="store_true",
                    help="chỉ THÊM từ vựng mới (batch.create, không ghi đè; cập nhật totalWords). "
                         "Chỉ có tác dụng khi chạy thật.")
    ap.add_argument("--yes", action="store_true",
                    help="bỏ qua bước xác nhận ghi đè (chế độ mặc định)")
    args = ap.parse_args()

    topics = load_topics()
    topic_ids = {t["id"] for t in topics}
    vocab_rows, raw_rows = load_vocab(topic_ids)
    topic_docs, vocab_docs, badge_docs, counts = build_docs(topics, vocab_rows, load_badges())

    # ── Kiểm tra mới: LỖI (dừng, exit 1) — chạy ở cả --dry-run lẫn chạy thật ──
    errors = validate_cross_topic_duplicates(vocab_rows)
    for _, r in vocab_rows:
        errors += validate_lengths(r)
    if errors:
        print("PHÁT HIỆN LỖI DỮ LIỆU:")
        for e in errors:
            print("  -", e)
        sys.exit(1)

    # ── CẢNH BÁO (chỉ in, không chặn) ──
    warnings = []
    for (_, r), raw in zip(vocab_rows, raw_rows):
        warnings += validate_row_warnings(r, raw)
    if warnings:
        print("CẢNH BÁO DỮ LIỆU (không chặn, chỉ lưu ý):")
        for w in warnings:
            print("  -", w)

    # ── Bảng tóm tắt theo chủ đề ──
    print_summary_table(summarize_by_topic(vocab_rows), topics)

    print(f"\nDữ liệu hợp lệ: {len(topic_docs)} chủ đề, {len(vocab_docs)} từ vựng, {len(badge_docs)} huy hiệu")
    for t in topics:
        print(f"   - {t['id']:<11} {counts.get(t['id'], 0):>3} từ")

    if args.dry_run:
        if args.only_new:
            print("\n[ghi chú] --only-new chỉ có tác dụng khi chạy thật (cần --key); bỏ qua trong --dry-run.")
        print("\n[dry-run] Không ghi gì lên Firestore.")
        return
    if not args.key:
        sys.exit("Thiếu --key. Dùng --dry-run để chỉ kiểm tra, hoặc --key <serviceAccountKey.json> để nạp thật.")

    import firebase_admin                                # import muộn: chế độ --dry-run không cần cài thư viện
    from firebase_admin import credentials, firestore
    firebase_admin.initialize_app(credentials.Certificate(args.key))
    db = firestore.client()
    print("\nĐang ghi lên Firestore...")

    if args.only_new:
        run_only_new(db, topics, vocab_rows)
    else:
        if not should_proceed(args.yes):
            sys.exit("\nĐã hủy.")
        commit(db, "topics", topic_docs)
        commit(db, "vocabularies", vocab_docs)
        commit(db, "badges_master", badge_docs)

    print("\nXong. Mở Firebase Console > Firestore Database để kiểm tra.")


if __name__ == "__main__":
    main()
