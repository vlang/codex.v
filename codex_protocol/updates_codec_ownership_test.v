module codex_protocol

fn updates_codec_owned(literal &string) string {
	$if ownership ? {
		return literal.to_owned()
	} $else {
		return literal.clone()
	}
}

// V's production C generator removes assert statements, so this check must
// execute in the release build that selects the new encoder.
fn updates_codec_require(condition bool) {
	if !condition {
		panic('borrowed communication changed during response serialization')
	}
}

fn test_response_serialization_repeatedly_borrows_heap_communication() {
	author := '/root'
	recipient := '/root/reviewer'
	other := '/root/worker'
	content := 'review the existing changes'
	encrypted := 'owned ciphertext'
	communication := InterAgentCommunication{
		author:            AgentPath.from_string(updates_codec_owned(&author)) or { panic(err) }
		recipient:         AgentPath.from_string(updates_codec_owned(&recipient)) or { panic(err) }
		other_recipients:  [AgentPath.from_string(updates_codec_owned(&other)) or { panic(err) }]
		content:           updates_codec_owned(&content)
		encrypted_content: updates_codec_owned(&encrypted)
		trigger_turn:      true
	}
	first := communication.to_response_input_item()
	second := communication.to_response_input_item()
	updates_codec_require(first.content[0].text == second.content[0].text)
	updates_codec_require(first.content[0].text.contains(content))
	updates_codec_require(first.content[0].text.contains('"author":"/root"'))
	updates_codec_require(first.content[0].text.contains('"recipient":"/root/reviewer"'))
	updates_codec_require(first.content[0].text.contains('"other_recipients":["/root/worker"]'))
	updates_codec_require('${communication.author}' == author)
	updates_codec_require('${communication.recipient}' == recipient)
	updates_codec_require(*communication.author.as_str() == author)
	updates_codec_require(*communication.recipient.as_str() == recipient)
	updates_codec_require(*communication.other_recipients[0].as_str() == other)
	updates_codec_require(communication.content == content)
	updates_codec_require((communication.encrypted_content or { panic('ciphertext moved') }) == encrypted)
}

fn test_model_conversion_clones_owned_id_content_and_metadata() {
	author := '/root'
	recipient := '/root/reviewer'
	item_id := 'msg_owned'
	turn_id := 'turn_owned'
	content := 'review the existing changes'
	encrypted := 'owned ciphertext'
	for has_encrypted_content in [false, true] {
		for trigger_turn in [false, true] {
			communication := InterAgentCommunication{
				id:                                         ResponseItemId.from_server(updates_codec_owned(&item_id))
				author:                                     AgentPath.from_string(updates_codec_owned(&author)) or { panic(err) }
				recipient:                                  AgentPath.from_string(updates_codec_owned(&recipient)) or { panic(err) }
				content:                                    updates_codec_owned(&content)
				encrypted_content:                          if has_encrypted_content {
					?string(updates_codec_owned(&encrypted))
				} else {
					?string(none)
				}
				internal_chat_message_metadata_passthrough: InternalChatMessageMetadataPassthrough{
					turn_id: updates_codec_owned(&turn_id)
				}
				trigger_turn:                               trigger_turn
			}
			for _ in 0 .. 2 {
				item := communication.to_model_input_item()
				updates_codec_require(item.kind == 'agent_message')
				updates_codec_require(item.author == author)
				updates_codec_require(item.recipient == recipient)
				updates_codec_require((item.id or { panic('missing copied ID') }) == item_id)
				metadata := item.internal_chat_message_metadata_passthrough or { panic('missing copied metadata') }
				updates_codec_require(metadata.turn_id == turn_id)
				if has_encrypted_content {
					message_type := if trigger_turn { 'NEW_TASK' } else { 'MESSAGE' }
					updates_codec_require(item.content.len == 2)
					updates_codec_require(item.content[0].kind == 'input_text')
					updates_codec_require(item.content[0].text == 'Message Type: ${message_type}\nTask name: /root/reviewer\nSender: /root\nPayload:\n')
					updates_codec_require(item.content[1].kind == 'encrypted_content')
					updates_codec_require(item.content[1].encrypted_content == encrypted)
				} else {
					updates_codec_require(item.content.len == 1)
					updates_codec_require(item.content[0].kind == 'input_text')
					updates_codec_require(item.content[0].text == content)
				}
			}
			updates_codec_require(communication.content == content)
			updates_codec_require(*communication.author.as_str() == author)
			updates_codec_require(*communication.recipient.as_str() == recipient)
			if id := communication.id {
				updates_codec_require(*id.as_str() == item_id)
			} else {
				panic('borrowed ID moved')
			}
			if metadata := communication.internal_chat_message_metadata_passthrough {
				updates_codec_require(metadata.turn_id == turn_id)
			} else {
				panic('borrowed metadata moved')
			}
			if has_encrypted_content {
				updates_codec_require((communication.encrypted_content or { panic('ciphertext moved') }) == encrypted)
			} else {
				updates_codec_require(communication.encrypted_content == none)
			}
		}
	}
}

fn test_model_conversion_preserves_absent_id_and_metadata() {
	author := '/root'
	recipient := '/root/reviewer'
	content := 'owned plaintext'
	communication := InterAgentCommunication.new(AgentPath.from_string(updates_codec_owned(&author)) or { panic(err) },
		AgentPath.from_string(updates_codec_owned(&recipient)) or { panic(err) },
		[], updates_codec_owned(&content), false)
	for _ in 0 .. 2 {
		item := communication.to_model_input_item()
		updates_codec_require(item.id == none)
		updates_codec_require(item.internal_chat_message_metadata_passthrough == none)
		updates_codec_require(item.content[0].text == content)
	}
	updates_codec_require(communication.content == content)
}
