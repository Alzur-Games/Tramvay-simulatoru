@tool
extends Node
## Birdəfəlik ölçü aləti (7.1): audio/*.wav mənbə fayllarının tezliyi, müddəti, pik və RMS səviyyəsini (dBFS) hesablayır.
## Oyun bu faylı yükləmir. İşlətmək: World node-una qoş, run() çağır, sonra ayır. Yalnız oxuyur, heç nə yazmır.
## Böyük fayl (roll) üçün hər STRIDE-ci nümunə götürülür (təxmini RMS).

const FILES := ["roll", "horn", "scream", "crunch", "lever"]
const STRIDE_BIG := 64


func run() -> String:
	var out: Array = []
	for n in FILES:
		out.append(_probe("res://audio/%s.wav" % n, n))
	return "\n".join(out)


## Faylın RMS profilini block_s saniyəlik bloklarla verir (dBFS, tam ədəd). 24/16 bit PCM, hər kanalın ilk nümunəsi.
func profile(tag: String = "roll", block_s: float = 4.0) -> String:
	var f := FileAccess.open("res://audio/%s.wav" % tag, FileAccess.READ)
	if f == null:
		return "açılmadı"
	var total := f.get_length()
	f.seek(12)
	var ch := 2
	var rate := 48000
	var bits := 16
	var data_len := 0
	while f.get_position() + 8 <= total:
		var id := f.get_buffer(4).get_string_from_ascii()
		var sz := f.get_32()
		if id == "fmt ":
			f.get_16()
			ch = f.get_16()
			rate = f.get_32()
			f.get_32()
			f.get_16()
			bits = f.get_16()
			f.seek(f.get_position() + sz - 16 + (sz & 1))
		elif id == "data":
			data_len = mini(sz, total - f.get_position())
			break
		else:
			f.seek(f.get_position() + sz + (sz & 1))
	var bps := bits / 8
	var buf := f.get_buffer(data_len)
	f.close()
	var fr_block := int(rate * block_s)
	var nblocks := data_len / (bps * ch) / fr_block
	var res: Array = []
	for b in nblocks:
		var s2 := 0.0
		var c := 0
		var fr := b * fr_block
		while fr < (b + 1) * fr_block:
			var i := fr * bps * ch
			var v := 0.0
			if bits == 24:
				var raw: int = buf[i] | (buf[i + 1] << 8) | (buf[i + 2] << 16)
				if raw >= 0x800000:
					raw -= 0x1000000
				v = float(raw) / 8388608.0
			else:
				v = float(buf.decode_s16(i)) / 32768.0
			s2 += v * v
			c += 1
			fr += 37
		res.append(int(round(_db(sqrt(s2 / maxf(1.0, float(c)))))))
	return "%s blok=%.1f s: %s" % [tag, block_s, str(res)]


func _db(x: float) -> float:
	return 20.0 * log(maxf(x, 0.000001)) / log(10.0)


func _probe(path: String, tag: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return "%s: açılmadı" % tag
	var total := f.get_length()
	f.seek(12)
	var ch := 1
	var rate := 44100
	var bits := 16
	var fmt := 1
	var data_len := 0
	while f.get_position() + 8 <= total:
		var id := f.get_buffer(4).get_string_from_ascii()
		var sz := f.get_32()
		if id == "fmt ":
			fmt = f.get_16()
			ch = f.get_16()
			rate = f.get_32()
			f.get_32()
			f.get_16()
			bits = f.get_16()
			f.seek(f.get_position() + sz - 16 + (sz & 1))
		elif id == "data":
			data_len = mini(sz, total - f.get_position())
			break
		else:
			f.seek(f.get_position() + sz + (sz & 1))
	var bps := bits / 8
	var frames := data_len / (bps * ch)
	var dur := float(frames) / float(rate)
	var stride := STRIDE_BIG if data_len > 4000000 else 1
	var buf := f.get_buffer(data_len)
	f.close()
	var peak := 0.0
	var sum2 := 0.0
	var cnt := 0
	var win_max := 0.0          # ən yüksək ~50 ms RMS pəncərəsi
	var win_n := int(rate * 0.05)
	var w_sum := 0.0
	var w_cnt := 0
	var i := 0
	var step := bps * ch * stride
	while i + bps <= buf.size():
		var v := 0.0
		if fmt == 3 and bits == 32:
			v = buf.decode_float(i)
		elif bits == 16:
			v = float(buf.decode_s16(i)) / 32768.0
		elif bits == 24:
			var raw: int = buf[i] | (buf[i + 1] << 8) | (buf[i + 2] << 16)
			if raw >= 0x800000:
				raw -= 0x1000000
			v = float(raw) / 8388608.0
		elif bits == 32:
			v = float(buf.decode_s32(i)) / 2147483648.0
		else:
			v = (float(buf[i]) - 128.0) / 128.0
		peak = maxf(peak, absf(v))
		sum2 += v * v
		cnt += 1
		w_sum += v * v
		w_cnt += 1
		if w_cnt >= maxi(1, win_n / stride):
			win_max = maxf(win_max, sqrt(w_sum / float(w_cnt)))
			w_sum = 0.0
			w_cnt = 0
		i += step
	var rms := sqrt(sum2 / maxf(1.0, float(cnt)))
	return "%-7s %d Hz %dch %dbit fmt%d  %.2f s  pik %.1f dBFS  RMS %.1f dBFS  maksRMS(50ms) %.1f dBFS" % [tag, rate, ch, bits, fmt, dur, _db(peak), _db(rms), _db(win_max)]
