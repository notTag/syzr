download_site="https://download.syzr.site"
update_feed_url="$download_site/appcast.xml"
update_key_account="syzr"
update_public_key="nAXahEODYpYtzF4iKDT4NJJehJvtRVCMlAjRgdQ5vnk="

newest_build_in_feed() {
  xmllint --xpath "//*[local-name()='item']/*[local-name()='version']/text()" "$1" 2>/dev/null \
    | awk '/^[0-9]+$/' | sort -n | tail -n 1
}

feed_item_value() {
  xmllint --xpath "string(//*[local-name()='item'][*[local-name()='version']='$2']/$3)" "$1"
}
