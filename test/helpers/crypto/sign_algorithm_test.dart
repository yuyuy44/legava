// 由 JDK 25 + hutool-crypto 5.8.22 对拍生成的夹具（见
// legava_architecture_review.md「待办 33」）。
//
// RSA PKCS#1 v1.5 签名是确定性的：同一密钥 + 同一原文 + 同一算法 =>
// 同一签名，所以可以和 Java 侧逐字节比对。
//
// 说明：这里用 `package:test` 而不是 `flutter_test`，因为本机 `flutter test`
// 常因环境故障（OS error 231）跑不起来，纯 dart 才能验证。
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:legava/helpers/crypto/sign.dart';

const String privPem =
    '-----BEGIN PRIVATE KEY-----\nMIIEvwIBADANBgkqhkiG9w0BAQEFAASCBKkwggSlAgEAAoIBAQDFfYe4D2kpRTCq\nO6KUxDaN/fXk/UyueLCyQRrlZGUK3UQEquklsVgAD4/UlHM8O6gQ03d1+r36x+UX\nfEd4rrk4QShNuFIVqVAU3UbVeKkSHZB4nQ5fkckOw39nIlYh6PONwJMMRFT0QQQB\n54FPTcKi/xXYDsZ76QeiFuaTNcw7w4N6Sivjo8qhoDfVnQc2yfMHiwh48340osBh\nSk7MbWnR1El3K1zXpc+dIuVrBZ8lfbMAGrAYCQFHCUzSPapuxHsAcBhwQ1qUcBT7\nxBCUl//hrO4eL1B2Ci6goBXiXDwjSoNrIo0YHuEdB+9B4SaAmshsp45xaV877rVL\nYZa9TFnXAgMBAAECggEAAgQ38bVX6F/NppH+T9DjEmHAntUb8SodT8H3bCvcFkIl\nHXvAmVhtYsQbPrCXWUrt+oyrixeuKencQ82f4zJm2hVcO9Lrz6R6GK8bt+FIBKiA\nSaL85b/qKCLvNuve/5tOeqjijNJZIGIA5aNqABfLVXkPot71FYh5wfoZjPDp2XBZ\n2oZaLJfle9mXvCTKDNeI/WpZVU3+DgkBCpRXBy164STgrY2zRzLIWq0iV+PK2X+/\noFr0XEXSJa4nwYe6RlBMvvrDMGbuZCHWRjlFAIGutgq/wYrsyYP5+idMr9xwGWJU\nKjrsqToKcE5+limm3Qgb4UMFoMr31eBUspX/RgSNYQKBgQDTqv+xw3Bs294tjh85\njxU2a2XlIiYGfyLq05d/erdWIrrkKoPerVNxX2QFz9eU76COagGuSvsDFtbDOWdu\nuvFFQjAL6tWlkAmthI62/zlUX7xyP2p6vftbm8RH2BV8VViO5k4Aj4w5WcyIkm0L\nPDh2GPly/WkYtAp9YnlyBGnudwKBgQDu2l7N7azNIdz6gO5EZDbfkeCgoly6dMJv\nYGjvAGm7tdLAwkakA6jOy32TJc7RKRL5D8lJgkHsx/XMOE8igEcauq0kn6bqfQMZ\nt8gKircF5f7X9PPDojbuxN1Ew+Z8STj3TUKkUn18t/jP1KmXh9qLcT0qQLNUrneK\no7cqQ4DnoQKBgQCje72F1QeubJtL4Ctpz4N4xraqpRdtiSC08rxeb6/OzYA/3j5/\n7Ks4M48TlhZSKEp/9Ixby/nXxvoVSu8CbU0QSzDE45okB/4RkQKRgMsMyezI6QYa\ny0Wq2cJeIx1lLJ37sRGqCTUqzprVGRMzzE1nmZ6BHAziUZyQf1CBqbsPvQKBgQC0\njCarnORJLza9uKXi1qnP95IHepODcezjicnoF7TU6k0D3hbNteJtZs5mY2bhHh40\nXCV4RlkU5dW76DiRSMv2vXNRwsjGaXblgtFYfqB4efFYRtXYZI8Hj5H+f+KCwkqo\nTSN52Mz4cIxIdWU4oL2nOBLXFI86DKNaDgTPkrUm4QKBgQDTjZS6ggGj/tYGhC57\nvNhqhwG92G6ie8DRy0ARrKHVM4kiv8zuYBUBudWhrcrLJX7yqrfiexK5F9UiNcyC\nPCYrFD9a6O3URUYwACY01Ty6juItGgMROGllV9ra4UfThGCHXpYh45KMd3SVb4gM\n2CRoAHPTOqT++rHKgLjFj11+xA==\n-----END PRIVATE KEY-----';

const String pubPem =
    '-----BEGIN PUBLIC KEY-----\nMIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAxX2HuA9pKUUwqjuilMQ2\njf315P1MrniwskEa5WRlCt1EBKrpJbFYAA+P1JRzPDuoENN3dfq9+sflF3xHeK65\nOEEoTbhSFalQFN1G1XipEh2QeJ0OX5HJDsN/ZyJWIejzjcCTDERU9EEEAeeBT03C\nov8V2A7Ge+kHohbmkzXMO8ODekor46PKoaA31Z0HNsnzB4sIePN+NKLAYUpOzG1p\n0dRJdytc16XPnSLlawWfJX2zABqwGAkBRwlM0j2qbsR7AHAYcENalHAU+8QQlJf/\n4azuHi9QdgouoKAV4lw8I0qDayKNGB7hHQfvQeEmgJrIbKeOcWlfO+61S2GWvUxZ\n1wIDAQAB\n-----END PUBLIC KEY-----';

void main() {
  group('Sign 算法路由（对齐 Signature.getInstance）', () {
    test('MD2withRSA', () {
      final sign = Sign('MD2withRSA')..setPrivateKey(privPem);
      expect(sign.signHex('hello'), 'aa7016750608d638aad937ee9f45c6e3a7f148ac5041f88fae8cf14a92ccc2376265fe9d0f949a492535453ec9d39f5c34705755fc934493b04297432e8d7143a33b29d7100566985e0da0abf5576072c7a364b52cfa709722ee17d2644acde261de9fd7dd7aa84204771116276b743297c6adb1895ac2a2f85a90df5658e979ac0bc0c3d2faf223b8bb979792a4af7b5e6d4056be33df219cebdeb04c7d8b15954e9acedb1ed3dfdfd3c7a5bc31efb4b9c98315bb951f0b29b3ff589b71137291b6bedb9709e1758e5e80a20e832d3bdc4ce7eb8ba6b8a281a0feff2de4888baea70f1527b8e7457c58592f2b566c847fafacffaede93165e73cb210747b20e');
      expect(sign.signBase64('hello'), 'qnAWdQYI1jiq2Tfun0XG46fxSKxQQfiProzxSpLMwjdiZf6dD5SaSSU1RT7J059cNHBXVfyTRJOwQpdDLo1xQ6M7KdcQBWaYXg2gq/VXYHLHo2S1LPpwlyLuF9JkSs3iYd6f1916qEIEdxEWJ2t0MpfGrbGJWsKi+FqQ31ZY6XmsC8DD0vryI7i7l5eSpK97Xm1AVr4z3yGc696wTH2LFZVOms7bHtPf39PHpbwx77S5yYMVu5UfCymz/1ibcRNykba+25cJ4XWOXoCiDoMtO9xM5+uLpriigaD+/y3kiIuupw8VJ7jnRXxYWS8rVmyEf6+s/67ekxZec8shB0eyDg==');
    });

    test('MD5withRSA', () {
      final sign = Sign('MD5withRSA')..setPrivateKey(privPem);
      expect(sign.signHex('hello'), 'bf2642c40a3d04b18a9f13cac61ae0267030f60ae6cb9dd9f4f41ffade89c7547e156fcc1e160d3e0d20eaf34e57c22feb4725d5b41662831f10216904d3a60be5b7b1fb24feb54421aad1675a51232ef1a59a271ef99279c8449044deb5dd120df6ee0e78495287c076a9ff74af834d3dc2654f61c2e80e913a682f0125101ec5a2d68ebdd6cb570d4157aea4423313654b3315caebd97a35bf618204134e1fcc20c87deacd9b0f13c14a95cbac55ded1393afd0d925a6f3cd48486da87418afaf812c08a6640b680c96b7762354dd1e604ad247f0f49e3ab7aa7e364533955e0552b435c10051318b55fc7172584c726914ca503c8f05580902127dc7ce48d');
      expect(sign.signBase64('hello'), 'vyZCxAo9BLGKnxPKxhrgJnAw9grmy53Z9PQf+t6Jx1R+FW/MHhYNPg0g6vNOV8Iv60cl1bQWYoMfECFpBNOmC+W3sfsk/rVEIarRZ1pRIy7xpZonHvmSechEkETetd0SDfbuDnhJUofAdqn/dK+DTT3CZU9hwugOkTpoLwElEB7FotaOvdbLVw1BV66kQjMTZUszFcrr2Xo1v2GCBBNOH8wgyH3qzZsPE8FKlcusVd7ROTr9DZJabzzUhIbah0GK+vgSwIpmQLaAyWt3YjVN0eYErSR/D0njq3qn42RTOVXgVStDXBAFExi1X8cXJYTHJpFMpQPI8FWAkCEn3HzkjQ==');
    });

    test('SHA1withRSA', () {
      final sign = Sign('SHA1withRSA')..setPrivateKey(privPem);
      expect(sign.signHex('hello'), '4260b1590f9f46856713029f007ea77f6f8b5a8295fb3b53d67e8384ebadb909c6024d5d37e962cb3a8aa66aad2fc9ae5c65dcb7603f3663f619a196d47eab4f3a867173452d94840b28f6562d1de54eb2216fdcbe784db06b1197a9f1983c242036b01297bff777d1e9042542815a0ef1c622d7c861328d85ce477b08468664248373293403251e104fd194ae80c36b78a2a882d0b217d4e3237e30d907f212795f66f47a0de4ea5f70473c4692dd6cf640199a24d1d14fedfcc0577682845246e6b35fc28b4696140354128f5a61ad2a2b50e223db6f5079ad3eaeb2c404499689a8eccd91d65351b5b207d2dd83df872f37ebfec32391e608bcc7480caaae');
      expect(sign.signBase64('hello'), 'QmCxWQ+fRoVnEwKfAH6nf2+LWoKV+ztT1n6DhOutuQnGAk1dN+liyzqKpmqtL8muXGXct2A/NmP2GaGW1H6rTzqGcXNFLZSECyj2Vi0d5U6yIW/cvnhNsGsRl6nxmDwkIDawEpe/93fR6QQlQoFaDvHGItfIYTKNhc5HewhGhmQkg3MpNAMlHhBP0ZSugMNreKKogtCyF9TjI34w2QfyEnlfZvR6DeTqX3BHPEaS3Wz2QBmaJNHRT+38wFd2goRSRuazX8KLRpYUA1QSj1phrSorUOIj229Qea0+rrLEBEmWiajszZHWU1G1sgfS3YPfhy836/7DI5HmCLzHSAyqrg==');
    });

    test('SHA224withRSA', () {
      final sign = Sign('SHA224withRSA')..setPrivateKey(privPem);
      expect(sign.signHex('hello'), '11727e5f219a7fad5176986a8814c7aac8c67ae0eb4087178954c86f8a97573a60e7abbaf027c8f98ef019e2ac734c47aec0b779518a158edb5e53e4d369edb7d2e4c7f1ac64f384f862a5e5936e54d0ed018950d951c3fe41f6141eda8efcd5ea34cb1695129c39c740b5964600635595099bb85aaa2de01db359c3ab2763f82fc8108e4d634dfe2286bb052642cd985f073fd012d44ce56f3f545e2d969be2b3a4f4a28c115def7f567874017562367ed9e4bb20bdb086a4890e47034547c7dffc146c6ca2c26af20b829562238ec09f87fd4dfeea23a106cc7962c90ef475dd8bba2acf1fcc303b13d2f251a56bc6642e9b4a6c70bfe7608f245fc98fe42a');
      expect(sign.signBase64('hello'), 'EXJ+XyGaf61RdphqiBTHqsjGeuDrQIcXiVTIb4qXVzpg56u68CfI+Y7wGeKsc0xHrsC3eVGKFY7bXlPk02ntt9Lkx/GsZPOE+GKl5ZNuVNDtAYlQ2VHD/kH2FB7ajvzV6jTLFpUSnDnHQLWWRgBjVZUJm7haqi3gHbNZw6snY/gvyBCOTWNN/iKGuwUmQs2YXwc/0BLUTOVvP1ReLZab4rOk9KKMEV3vf1Z4dAF1YjZ+2eS7IL2whqSJDkcDRUfH3/wUbGyiwmryC4KVYiOOwJ+H/U3+6iOhBsx5YskO9HXdi7oqzx/MMDsT0vJRpWvGZC6bSmxwv+dgjyRfyY/kKg==');
    });

    test('SHA256withRSA', () {
      final sign = Sign('SHA256withRSA')..setPrivateKey(privPem);
      expect(sign.signHex('hello'), '71baafd360dfb55b687804b8748ae666391109f8bc361f7815b5e602215f2ba05cf50321e72665176850378a9fc8598cd1bdbc65d039d9a0968b9bf0cac67319404ecdc63863c5eb7d69764a05f42f5b08242a974433acf6a5d4b80ca00af6fa924c0fc529d19ab89bb9c276c7c6f65b930f8966a0de12ddd533cb2e60d13a5728d10f8140fb0174604d72e7256767914aae903c0d41b30cdeb22698862006344759b293738d8e311172f23252519dfd54241656e653741e0011726646975fec47f4bb25424d9c8e0b309514984ee328931529fe51d0eb3bcc8ff82ae0452f14cdfa714ec8f41a5474d4c830fd1f4f87536e9631f31fd6153939d3fc62b003d9');
      expect(sign.signBase64('hello'), 'cbqv02DftVtoeAS4dIrmZjkRCfi8Nh94FbXmAiFfK6Bc9QMh5yZlF2hQN4qfyFmM0b28ZdA52aCWi5vwysZzGUBOzcY4Y8XrfWl2SgX0L1sIJCqXRDOs9qXUuAygCvb6kkwPxSnRmribucJ2x8b2W5MPiWag3hLd1TPLLmDROlco0Q+BQPsBdGBNcuclZ2eRSq6QPA1BswzesiaYhiAGNEdZspNzjY4xEXLyMlJRnf1UJBZW5lN0HgARcmZGl1/sR/S7JUJNnI4LMJUUmE7jKJMVKf5R0Os7zI/4KuBFLxTN+nFOyPQaVHTUyDD9H0+HU26WMfMf1hU5OdP8YrAD2Q==');
    });

    test('SHA384withRSA', () {
      final sign = Sign('SHA384withRSA')..setPrivateKey(privPem);
      expect(sign.signHex('hello'), '41537a58ef3f63f5d219b22eee09528ad2cb2b7419b41461339fae11bdd9fbc77ba048bfd398a56d5b7d3a24d2920af33a0e2e2468874b78970810f860fbbe7e2cebe14ad7547dfac7009cf5c77e2ce305928218674d041e7a7201741525d6f2a5e0f875c0f49d5207167e26a1c196dd92569f226f81edcb141f99277e6646b87150c7b6d979a5629fe1774cbdd2b3a950e0310da43f2a1d5f0534b1ec7ec5a7dff857d6dd78552f193d795f78aff5ab74bd3731dea9fdec994b6ca425fa341dc82812b294614016f630f2d4f82062a416b995b2b51c8e92e7d8aa89bbcf0aa9b4edd9bb1584287e68f47f90f02ffa77a91ea0dda343132bad04340a478dda41');
      expect(sign.signBase64('hello'), 'QVN6WO8/Y/XSGbIu7glSitLLK3QZtBRhM5+uEb3Z+8d7oEi/05ilbVt9OiTSkgrzOg4uJGiHS3iXCBD4YPu+fizr4UrXVH36xwCc9cd+LOMFkoIYZ00EHnpyAXQVJdbypeD4dcD0nVIHFn4mocGW3ZJWnyJvge3LFB+ZJ35mRrhxUMe22XmlYp/hd0y90rOpUOAxDaQ/Kh1fBTSx7H7Fp9/4V9bdeFUvGT15X3iv9at0vTcx3qn97JlLbKQl+jQdyCgSspRhQBb2MPLU+CBipBa5lbK1HI6S59iqibvPCqm07dm7FYQofmj0f5DwL/p3qR6g3aNDEyutBDQKR43aQQ==');
    });

    test('SHA512withRSA', () {
      final sign = Sign('SHA512withRSA')..setPrivateKey(privPem);
      expect(sign.signHex('hello'), '54c46f0e40e7044b68f6f4814bf561a761fec9dee8d2588086625bc3f97f2e920ab7a0a67ddda91f5e66787dedcd5981f6b2b11abe863e7271a654f3851d65e2d322427cf6e03162010db50ecd1631067744943c8a381247d27cfdbf4ef7ca2f1957b68fab7427cf1d9cf6bb73757144cbd05e20125a343959360dcd783bdcde8cb54bf809f12343f4edd8dae4b0c1c514f63d488cd171a02c9267ba021b8f6bffe51ccbfe9c61ec62a93caefbae6c631a6d515bdc5bf86189aa1159a23d2b50c06f477ae8d2862faf6388aba4ceb3998c79b8800f91fd9d85f47578ad73875e51cb52d1b57a4a61a0ec449245deeb43069a7648666b7ae53a5f9d68d6391f0f');
      expect(sign.signBase64('hello'), 'VMRvDkDnBEto9vSBS/Vhp2H+yd7o0liAhmJbw/l/LpIKt6Cmfd2pH15meH3tzVmB9rKxGr6GPnJxplTzhR1l4tMiQnz24DFiAQ21Ds0WMQZ3RJQ8ijgSR9J8/b9O98ovGVe2j6t0J88dnPa7c3VxRMvQXiASWjQ5WTYNzXg73N6MtUv4CfEjQ/Tt2NrksMHFFPY9SIzRcaAskme6AhuPa//lHMv+nGHsYqk8rvuubGMabVFb3Fv4YYmqEVmiPStQwG9HeujShi+vY4irpM6zmYx5uIAPkf2dhfR1eK1zh15Ry1LRtXpKYaDsRJJF3utDBpp2SGZreuU6X51o1jkfDw==');
    });

    test('大小写不敏感（JCA 标准算法名不区分大小写）', () {
      final a = Sign('SHA256withRSA')..setPrivateKey(privPem);
      final b = Sign('sha256withrsa')..setPrivateKey(privPem);
      final c = Sign('SHA-256withRSA')..setPrivateKey(privPem);
      final x = a.signHex('hello');
      expect(b.signHex('hello'), x);
      expect(c.signHex('hello'), x);
    });

    test('SHA512withRSA 不会再被静默算成 SHA-256', () {
      final sha512 = Sign('SHA512withRSA')..setPrivateKey(privPem);
      final sha256 = Sign('SHA256withRSA')..setPrivateKey(privPem);
      expect(sha512.signHex('hello'), isNot(sha256.signHex('hello')));
    });

    test('签名字节与 signHex 一致', () {
      final sign = Sign('SHA256withRSA')..setPrivateKey(privPem);
      final bytes = sign.sign(Uint8List.fromList(utf8.encode('hello')));
      expect(bytes.length, 256);
      expect(base64Encode(bytes), sign.signBase64('hello'));
    });
  });

  group('Sign 验签', () {
    test('本端签名本端验签通过', () {
      final sign = Sign('SHA256withRSA')
        ..setPrivateKey(privPem)
        ..setPublicKey(pubPem);
      final sig = sign.signBase64('hello');
      expect(sign.verifyBase64('hello', sig), isTrue);
    });

    test('原文被改则验签失败', () {
      final sign = Sign('SHA256withRSA')
        ..setPrivateKey(privPem)
        ..setPublicKey(pubPem);
      final sig = sign.signBase64('hello');
      expect(sign.verifyBase64('hellp', sig), isFalse);
    });

    test('换算法验签同一签名失败', () {
      final sign256 = Sign('SHA256withRSA')
        ..setPrivateKey(privPem)
        ..setPublicKey(pubPem);
      final verifier = Sign('SHA512withRSA')..setPublicKey(pubPem);
      final sig = sign256.signBase64('hello');
      expect(verifier.verifyBase64('hello', sig), isFalse);
    });

    test('未设置公钥验签抛 StateError', () {
      final sign = Sign('SHA256withRSA')..setPrivateKey(privPem);
      expect(
        () => sign.verifyBase64('hello', 'AAAA'),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('Sign 不支持的算法（对齐 JCA 的 NoSuchAlgorithmException）', () {
    for (final alg in [
      'RSA',
      'abc',
      '',
      'NONEwithRSA',
      'SHA256withECDSA',
      'SHA1withDSA',
      'DSA',
      'RSASSA-PSS',
      'SHA3-256withRSA',
      'SHA512/224withRSA',
    ]) {
      test('$alg 构造即抛 UnsupportedError', () {
        expect(() => Sign(alg), throwsA(isA<UnsupportedError>()));
      });
    }
  });
}
