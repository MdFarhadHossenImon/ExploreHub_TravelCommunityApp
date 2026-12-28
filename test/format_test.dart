import 'package:explorehub/core/media_compress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:explorehub/data/models.dart';
import 'package:explorehub/core/tab_url.dart';

void main() {
  test('tidyPlace fixes spacing around commas', () {
    expect(tidyPlace('Sitha Pahar, Kaptai , Rangamati'), 'Sitha Pahar, Kaptai, Rangamati');
    expect(tidyPlace('Fultoli Beach,  Baskhali, Chattogram'), 'Fultoli Beach, Baskhali, Chattogram');
    expect(tidyPlace('Kaptai Lake, '), 'Kaptai Lake');
    expect(tidyPlace('Dhaka,Bangladesh'), 'Dhaka, Bangladesh');
  });
  test('tab paths', () {
    expect(tabFromPath('/watch'), 2);
    expect(tabFromPath('/menu/open'), 4);
    expect(tabFromPath('/nope'), null);
    expect(tabFromPath(''), null);
  });

  test('file sizes read naturally', () {
    expect(megabytes(48 * 1024), '48 KB');
    expect(megabytes(5071000), '4.8 MB');
    expect(megabytes(82 * 1024 * 1024), '82 MB');
  });
}
